--!strict
-- handlers/services/stop_all.luau — "Parar tudo": para todos os serviços do
-- servidor, depois de dizer quantos são.

local State = require("../../infra/state")
local Stream = require("../shell/stream")

local M = {}

local function running_count(): number
    local status = State.snap and State.snap.status
    return if status then status.services_running else 0
end

function M.run(): ()
    local api = State.api
    if not api then
        return
    end
    local count = running_count()
    if count == 0 then
        toast {
            message = i18n.tr("Nenhum serviço está rodando."),
            kind = "info",
        }
        return
    end
    local confirmed = confirm {
        title = string.format(
            i18n.tr("Parar os %d serviço(s) em execução?"),
            count
        ),
        message = i18n.tr(
            "Todos os serviços em execução serão parados agora. Você pode "
                .. "reiniciá-los depois com um novo deploy."
        ),
        confirm_label = i18n.tr("Parar todos"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    local response, problem = api:fetch("StopAllManaged")
    if not response then
        toast { message = problem or "", kind = "error" }
        return
    end
    local result = response.StopAllResult
    toast {
        message = string.format(
            i18n.tr("%d serviço(s) parado(s)."),
            if result then result.count else 0
        ),
        kind = "success",
    }
    Stream.refresh_now()
    broadcast("server_changed")
end

return M
