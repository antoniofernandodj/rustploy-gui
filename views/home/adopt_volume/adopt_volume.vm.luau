--!strict
local Stores = require("../../scripts/infra/screen_stores")
local H = {}

local Mod = require("../../scripts/handlers/services/volumes")
local State = require("../../scripts/infra/state")

function H.volumes_adopt_cancel(): ()
    Stores.volumes.set { volumes_adopt_open = false }
end

function H.adopt(service_id: string, typed_target: string): ()
    local api = State.api
    local target = typed_target:match("^%s*(.-)%s*$") or ""
    if not api or service_id == "" or target == "" then
        toast {
            message = i18n.tr("Escolha o serviço e o caminho no container."),
            kind = "error",
        }
        return
    end
    local attach_ok, attach_response = api:rpc_checked {
        ServiceVolumeAttach = {
            service_id = service_id,
            volume = {
                host_path = State.session.volumes_adopt_name,
                container_path = target,
                read_only = false,
            },
        },
    }
    if attach_ok then
        toast {
            message = string.format(
                i18n.tr("%s montado em %s: vale no próximo deploy"),
                State.session.volumes_adopt_name,
                target
            ),
            kind = "success",
        }
        Stores.volumes.set { volumes_adopt_open = false }
        Mod.load()
    else
        toast { message = tostring(attach_response), kind = "error" }
    end
end

return {
    store = Stores.adopt_volume,
    state = { service = "", target = "" },
    reset_on = { "session" },
    commands = {
        volumes_adopt_cancel = function(_vm: HomeAdoptVolumeVm)
            H.volumes_adopt_cancel()
        end,
        mount = function(vm: HomeAdoptVolumeVm)
            H.adopt(vm.service, vm.target)
        end,
    },
}
