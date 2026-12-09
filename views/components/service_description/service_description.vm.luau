--!strict
local H = {}


local Mod = require("../../scripts/handlers/services/service_description")

function H.change(value: string): ()
    Mod.service_description_change(value)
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
            H.change(value)
        end,
    },
}
