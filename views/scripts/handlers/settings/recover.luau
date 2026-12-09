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

function M.apply(info: any): ()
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
        M.apply(response.ServerRecover)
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

return M
