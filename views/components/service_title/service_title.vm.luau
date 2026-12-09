--!strict
local Handler = require("../../scripts/handlers/services/services")

return {
    state = { typed = "" },
    reset_on = { "owner", "server", "revision" },
    init = function(vm)
        vm.typed = vm.props.server
    end,
    commands = {
        change = function(vm, value: string)
            vm.typed = value
            Handler.title_change(value)
        end,
    },
}
