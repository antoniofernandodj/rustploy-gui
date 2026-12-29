--!strict
--!nolint FunctionUnused
-- handlers/settings/recover.luau — Settings → Recuperar: recuperar este
-- servidor a partir do git + chave de recuperação + backups no S3
-- (docs/arquivo/plano-backup-de-dados-para-s3.md, Fase 4). A webui faz o mesmo
-- em `webui/app.js` (`recover*`): mude os dois juntos.
--
-- A chave e o token só vivem no campo: somem ao enviar, deem certo ou não, e
-- nunca ficam em outro lugar. O que o daemon devolveu mora em `M.current`; o
-- store só leva a revisão (`recover_rev`), que faz a aba reler.

local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local RecoveryKit = require("../../domain/recovery_kit")

local M = {}

local POLL_MS = 3000
local poll_timer: any = nil

export type ServiceRow = {
    kind: string,
    who: string,
    backup: string,
    step: string,
}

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
function M.service_row(service: any): ServiceRow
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

M.current = {
    phase = "idle",
    projects = 0,
    destination_error = "",
    message = "",
    services = {} :: { ServiceRow },
}

function M.apply(info: any): ()
    local rows: { ServiceRow } = {}
    for _, service in ipairs(info.services or {}) do
        table.insert(rows, M.service_row(service))
    end
    M.current = {
        phase = tostring(info.phase or "idle"),
        projects = info.projects or 0,
        destination_error = info.destination_error or "",
        message = info.message or "",
        services = rows,
    }
    Stores.settings.set { recover_rev = Stores.settings.recover_rev + 1 }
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
    if
        M.current.phase == "running"
        and Stores.settings.settings_tab == "recover"
    then
        poll_timer = after(POLL_MS, function(): ()
            poll_timer = nil
            M.load()
        end)
    end
end

--- O anúncio do kit lido. Quem o mostra é o formulário (recover_form).
function M.kit_message(kit: RecoveryKit.Kit): string
    local origin = if kit.server ~= "" then kit.server else "?"
    return string.format(
        i18n.tr(
            "arquivo de recuperação de %s (%s) carregado: confira e restaure"
        ),
        origin,
        string.sub(kit.created_at, 1, 10)
    )
end

return M
