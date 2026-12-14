--!strict
local Handler = require("../../scripts/handlers/projects/projects")

return {
    state = { typed = "" },
    reset_on = { "owner", "server", "revision" },
    init = function(vm: ComponentsProjectDescriptionVm)
        vm.typed = vm.props.server
    end,
    commands = {
        change = function(vm: ComponentsProjectDescriptionVm, value: string)
            vm.typed = value
            Handler.description_change(value)
        end,
    },
}
