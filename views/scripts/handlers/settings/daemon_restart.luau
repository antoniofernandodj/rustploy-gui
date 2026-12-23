--!strict
-- handlers/settings/daemon_restart.luau — acompanha o daemon enquanto ele se
-- atualiza (ou volta de versão) e reinicia. Uma janela pergunta a cada 5 s; as
-- outras só ficam sabendo, para reconectar em vez de voltar ao login.

local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")

local M = {}

local POLL_MS = 5000
local TIME_LIMIT_SECONDS = 300

local FINAL_STAGES: { [string]: string } = {
    Succeeded = "success",
    RolledBack = "info",
    Failed = "error",
}

-- A versão que o daemon tinha na última resposta: mudou, ele voltou.
local last_version = ""

local function say(message: string): ()
    Stores.updates.set { update_progress_message = message }
end

--- O daemon vai cair: até o prazo, a queda da conexão é esperada.
function M.expect(): ()
    State.restart_deadline = os.time() + TIME_LIMIT_SECONDS
end

--- O daemon voltou: a tela mostra a versão nova já, sem esperar a consulta ao
--- GitHub (que o daemon recém-iniciado ainda não fez).
function M.refresh(version: string): ()
    State.restart_deadline = 0
    if version ~= "" then
        Stores.shell.set { daemon_version = version }
        Stores.updates.set { update_current_version = version }
        if version == Stores.updates.update_latest_version then
            Stores.updates_shared_2.set { update_is_available = false }
        end
    end
    require("../shell/stream").refresh_now()
    require("settings").update_check(false)
end

local function running_version(): string?
    local api = State.api
    if not api then
        return nil
    end
    local ok, response = api:rpc("DaemonStatus")
    if ok and response.DaemonStatus then
        return tostring(response.DaemonStatus.version or "")
    end
    return nil
end

local function wait_and_poll(): ()
    after(POLL_MS, function(): ()
        M.poll()
    end)
end

function M.poll(): ()
    -- Desconectou ou trocou de servidor no meio.
    if State.api == nil or State.restart_deadline == 0 then
        return
    end
    local version = running_version()
    local stage = if version
        then require("settings").update_load_progress()
        else nil
    if version and version ~= last_version then
        last_version = version
        local deadline = State.restart_deadline
        M.refresh(version)
        broadcast("daemon_restarted", { version = version })
        -- Voltou, mas o instalador ainda confere se ele fica de pé: se não
        -- ficar, a versão anterior volta e o daemon cai de novo.
        State.restart_deadline = deadline
    end
    local kind = if stage then FINAL_STAGES[stage] else nil
    if kind then
        M.refresh(version or "")
        broadcast("daemon_restarted", { version = version or "" })
        toast {
            message = if stage == "Succeeded"
                then i18n.tr("Daemon atualizado")
                elseif stage == "RolledBack" then i18n.tr(
                    "Versão anterior restaurada"
                )
                else Stores.updates.update_progress_message,
            kind = kind,
        }
        return
    end
    if os.time() > State.restart_deadline then
        State.restart_deadline = 0
        if not version then
            say(
                i18n.tr(
                    "O daemon não voltou a responder em 5 minutos; confira o "
                        .. "servidor."
                )
            )
        end
        return
    end
    if not version then
        say(i18n.tr("Reiniciando o daemon…"))
    end
    wait_and_poll()
end

--- Chamado assim que o daemon aceita atualizar ou reverter.
function M.follow(): ()
    last_version = Stores.shell.daemon_version or ""
    M.expect()
    broadcast("daemon_restarting")
    wait_and_poll()
end

return M
