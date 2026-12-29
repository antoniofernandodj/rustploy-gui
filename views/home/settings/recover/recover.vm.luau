--!strict
-- recover.vm.luau — os botões da tela; a lógica está nos handlers.

local H = {}

local Mod = require("../../../scripts/handlers/settings/recover")
local State = require("../../../scripts/infra/state")

--- Passo 2: restaura os dados e sobe os serviços na ordem das dependências (em
--- segundo plano).
function H.recover_run(): ()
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
        Mod.load()
    else
        toast { message = tostring(response), kind = "error" }
    end
end

function H.recover_cancel(): ()
    if
        not confirm {
            title = i18n.tr("Cancelar a recuperação?"),
            message = i18n.tr(
                "A recuperação do servidor será interrompida e os passos que "
                    .. "ainda não rodaram não serão feitos."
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
        Mod.apply(response.ServerRecover)
        toast {
            message = tostring(i18n.tr("recuperação cancelada")),
            kind = "success",
        }
    else
        toast { message = tostring(response), kind = "error" }
    end
end

return {
    state = {
        phase = "idle",
        projects = 0,
        destination_error = "",
        message = "",
        services = json.array({}) :: { Mod.ServiceRow },
        services_count = 0,
    },
    -- `rev` avança quando o handler recebe do daemon um estado novo.
    reset_on = { "rev" },
    init = function(vm: HomeSettingsRecoverVm)
        local current = Mod.current
        vm.phase = current.phase
        vm.projects = current.projects
        vm.destination_error = current.destination_error
        vm.message = current.message
        vm.services = json.array(current.services)
        vm.services_count = #current.services
    end,
    commands = {
        recover_run = function(_vm: HomeSettingsRecoverVm)
            H.recover_run()
        end,
        recover_cancel = function(_vm: HomeSettingsRecoverVm)
            H.recover_cancel()
        end,
    },
}
