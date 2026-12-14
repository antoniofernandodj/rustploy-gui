--!strict
local Stores = require("../../scripts/infra/screen_stores")
local Target = require("../../scripts/handlers/projects/move_target")

return {
    store = Stores.move_target_picker,
    state = { chosen = "" },
    reset_on = { "owner" },
    init = function(vm: ComponentsMoveTargetPickerVm)
        vm.chosen = Target.get()
    end,
    commands = {
        pick = function(vm: ComponentsMoveTargetPickerVm, service_id: string?)
            vm.chosen = tostring(service_id or "")
            Target.set(vm.chosen)
        end,
    },
}
