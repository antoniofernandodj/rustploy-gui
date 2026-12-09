--!strict
return {
    state = { command_text = "" },
    reset_on = { "value" },
    init = function(vm)
        vm.command_text = vm.props.value
    end,
    commands = {},
}
