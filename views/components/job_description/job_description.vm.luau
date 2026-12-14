--!strict
local H = {}

local Mod = require("../../scripts/handlers/jobs/job_screen")

function H.description_change(value: string): ()
    Mod.job_description_change(value)
end

return {
    state = { typed = "" },
    reset_on = { "owner", "server", "revision" },
    init = function(vm: ComponentsJobDescriptionVm)
        vm.typed = vm.props.server
    end,
    commands = {
        change = function(vm: ComponentsJobDescriptionVm, value: string)
            vm.typed = value
            H.description_change(value)
        end,
    },
}
