--!strict
local Screens = require("../../scripts/infra/screen_stores")
local Target = require("../../scripts/handlers/projects/move_target")

return {
    store = Screens.move_target_picker,
    state = { chosen = "" },
    reset_on = { "owner" },
    init = function(vm)
        vm.chosen = Target.get()
    end,
    commands = {
        pick = function(vm, service_id: any)
            vm.chosen = tostring(service_id or "")
            Target.set(vm.chosen)
        end,
    },
}
