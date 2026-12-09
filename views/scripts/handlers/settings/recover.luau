--!strict
--!nolint FunctionUnused
-- handlers/settings/recover.luau — Settings → Recuperar: recuperar este servidor a
-- partir do git + chave de recuperação + backups no S3
-- (docs/arquivo/plano-backup-de-dados-para-s3.md, Fase 4). A webui faz o mesmo em
-- `webui/app.js` (`recover*`): mude os dois juntos.
--
-- A chave e o token só vivem no campo: somem ao enviar, deem certo ou não, e
-- nunca ficam em outro lugar do `ctx`.

local State = require("../../infra/state")
local Helpers = require("../../support/helpers")
local RecoveryKit = require("../../domain/recovery_kit")

local M = {}

local POLL_MS = 3000
local poll_timer: any = nil

local STEP_LABELS: { [string]: string } = {
    pending = "aguardando",
    restoring = "restaurando dados",
    starting = "subindo",
    ready = "pronto",
    blocked = "bloqueado",
    failed = "falhou",
}

--- O rótulo de uma etapa. A tradução acontece aqui, no ponto de uso (e não
--- numa tabela de módulo).
function M.step_label(step: string): string
    local source = STEP_LABELS[step]
    if source == nil then
        return step
    end
    return i18n.tr(source)
end

--- A linha de um serviço na tela, a partir do que o daemon devolveu. Pura
--- (recebe o rótulo de cada coisa).
function M.service_row(service: any): { [string]: string }
    local backup = if service.latest_backup ~= nil
        then i18n.tr("backup de ") .. tostring(service.latest_backup)
        else i18n.tr("sem backup: sobe vazio")
    local step = M.step_label(tostring(service.step))
    if service.error ~= nil then
        step = step .. ": " .. tostring(service.error)
    end
    return {
        kind = if service.kind == "database" then "BD" else "VOL",
        who = tostring(service.project) .. " / " .. tostring(service.name),
        backup = backup,
        step = step,
    }
end

local function apply(info: any): ()
    ctx.recover_phase = tostring(info.phase or "idle")
    ctx.recover_projects = info.projects or 0
    ctx.recover_destination_error = info.destination_error or ""
    ctx.recover_message = info.message or ""
    local rows = json.array {}
    for _, service in ipairs(info.services or {}) do
        table.insert(rows, M.service_row(service))
    end
    ctx.recover_services = rows
    ctx.recover_services_count = #rows
end

--- Lê em que ponto a recuperação está e, enquanto roda, repolla.
function M.load(): ()
    if poll_timer then
        poll_timer:cancel()
        poll_timer = nil
    end
    local api = State.api
    if not api then
        return
    end
    local ok, response = api:rpc_checked("ServerRecoverStatus")
    if ok and type(response) == "table" and response.ServerRecover ~= nil then
        apply(response.ServerRecover)
    end
    if ctx.recover_phase == "running" and ctx.settings_tab == "recover" then
        poll_timer = after(POLL_MS, function(): ()
            poll_timer = nil
            M.load()
        end)
    end
end

function M.recover_refresh(): ()
    M.load()
end

--- Anuncia o kit lido. Os campos são do formulário (recover_form).
function M.announce_kit(kit: RecoveryKit.Kit): ()
    local origin = if kit.server ~= "" then kit.server else "?"
    ctx.recover_message = string.format(
        i18n.tr(
            "arquivo de recuperação de %s (%s) carregado: confira e restaure"
        ),
        origin,
        string.sub(kit.created_at, 1, 10)
    )
end

--- "Carregar arquivo de recuperação": lê o `.rpkit` gerado junto com a chave
--- e preenche repositório, branch, token e chave.
function M.load_kit(): RecoveryKit.Kit?
    local path = open_file {
        title = i18n.tr("Arquivo de recuperação"),
        filters = {
            {
                name = i18n.tr("Arquivo de recuperação"),
                extensions = { "rpkit" },
            },
        },
    }
    if not path then
        return nil
    end
    local bytes, read_error = read_file(path)
    if bytes == nil then
        ctx.recover_message = i18n.tr("erro ao ler o arquivo: ")
            .. tostring(read_error)
        toast { message = ctx.recover_message, kind = "error" }
        return nil
    end
    local kit, decode_error = RecoveryKit.decode(bytes)
    if kit == nil then
        ctx.recover_message = tostring(decode_error)
        toast { message = ctx.recover_message, kind = "error" }
        return nil
    end
    M.announce_kit(kit)
    toast { message = ctx.recover_message, kind = "success" }
    return kit
end

--- Passo 1: traz a infra do git, recifra os segredos e lista o que foi achado.
--- Não toca em dado.
function M.start(form: any): boolean
    local api = State.api
    if not api then
        return false
    end
    local branch = Helpers.trim(form.branch)
    local ok, response = api:rpc_checked {
        ServerRecoverStart = {
            remote = Helpers.trim(form.remote),
            token = Helpers.trim(form.token),
            branch = if branch ~= "" then branch else nil,
            recovery_key = Helpers.trim(form.key),
        },
    }
    if ok and type(response) == "table" and response.ServerRecover ~= nil then
        apply(response.ServerRecover)
        toast {
            message = tostring(
                i18n.tr("infraestrutura restaurada; confira o resumo")
            ),
            kind = "success",
        }
    else
        toast { message = tostring(response), kind = "error" }
    end
    return true
end

--- Passo 2: restaura os dados e sobe os serviços na ordem das dependências (em
--- segundo plano).
function M.recover_run(): ()
    local api = State.api
    if not api then
        return
    end
    local confirmed = confirm {
        title = i18n.tr("Restaurar os dados e subir?"),
        message = i18n.tr(
            "Cada serviço tem os dados restaurados do S3 (volumes antes de "
                .. "subir, bancos depois) e sobe na ordem das dependências."
        ),
        confirm_label = i18n.tr("Restaurar"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    local ok, response = api:rpc_checked("ServerRecoverRun")
    if ok then
        toast {
            message = tostring(i18n.tr("recuperação iniciada")),
            kind = "success",
        }
        M.load()
    else
        toast { message = tostring(response), kind = "error" }
    end
end

function M.recover_cancel(): ()
    if
        not confirm {
            title = i18n.tr("Cancelar a recuperação?"),
            message = i18n.tr(
                "A recuperação do servidor será interrompida e os passos que ainda não rodaram não serão feitos."
            ),
            confirm_label = i18n.tr("Cancelar recuperação"),
            destructive = true,
        }
    then
        return
    end
    local api = State.api
    if not api then
        return
    end
    local ok, response = api:rpc_checked("ServerRecoverCancel")
    if ok and type(response) == "table" and response.ServerRecover ~= nil then
        apply(response.ServerRecover)
        toast {
            message = tostring(i18n.tr("recuperação cancelada")),
            kind = "success",
        }
    else
        toast { message = tostring(response), kind = "error" }
    end
end

return M
