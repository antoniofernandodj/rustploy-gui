--!strict
local Target = require("../../scripts/handlers/projects/move_target")

return {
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
