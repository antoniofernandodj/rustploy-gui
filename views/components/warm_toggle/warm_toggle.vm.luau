--!strict

local State = require("../../scripts/infra/state")
local Mod = require("../../scripts/handlers/settings/settings")

local H = {}

-- Toggle da aba Advanced do serviço: grava na hora (não é campo do spec).
function H.set_service_warm(value: boolean): ()
    if State.session.service_warm_choice_editable ~= true then
        Mod.warm_targets_publish()
        return
    end
    local service_id = State.loaded_service_id
    if service_id == "" then
        return
    end
    if Mod.warm_target_choice_set(service_id, value) then
        toast {
            message = tostring(i18n.tr("Escolha de aquecimento salva")),
            kind = "success",
        }
    else
        Mod.warm_targets_load()
    end
end

return {
    state = { switched = false },
    reset_on = { "owner", "server" },
    init = function(vm: ComponentsWarmToggleVm)
        vm.switched = vm.props.server == true
    end,
    commands = {
        flip = function(vm: ComponentsWarmToggleVm, checked: boolean | string)
            H.set_service_warm(checked == true or checked == "true")
        end,
    },
}
