--!strict
local Dotenv = require("../../scripts/handlers/jobs/dotenv_actions")

return {
    state = { typed = "" },
    reset_on = { "owner", "server", "revision" },
    init = function(vm)
        vm.typed = vm.props.server
    end,
    commands = {
        save = function(vm)
            Dotenv.import(vm.props.scope, vm.typed)
        end,
        cancel = function(vm)
            vm.typed = vm.props.server
            Dotenv.cancel(vm.props.scope)
        end,
    },
}
