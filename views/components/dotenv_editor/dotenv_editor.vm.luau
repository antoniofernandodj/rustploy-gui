--!strict
local EnvOwner = require("../../scripts/handlers/env_owner")

return {
    state = { typed = "" },
    reset_on = { "owner", "server", "revision" },
    init = function(vm: ComponentsDotenvEditorVm)
        vm.typed = vm.props.server
    end,
    commands = {
        save = function(vm: ComponentsDotenvEditorVm)
            EnvOwner.import_text(vm.props.scope, vm.typed)
        end,
        cancel = function(vm: ComponentsDotenvEditorVm)
            vm.typed = vm.props.server
            EnvOwner.cancel_text(vm.props.scope)
        end,
    },
}
