--!strict
local H = {}


local Mod = require("../../scripts/handlers/jobs/job_screen")

function H.name_change(value: string): ()
    Mod.job_name_change(value)
end

return {
    state = { typed = "" },
    reset_on = { "owner", "server", "revision" },
    init = function(vm)
        vm.typed = vm.props.server
    end,
    commands = {
        change = function(vm, value: string)
            vm.typed = value
            H.name_change(value)
        end,
    },
}
