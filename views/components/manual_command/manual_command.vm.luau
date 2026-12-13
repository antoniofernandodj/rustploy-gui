--!strict
local function copy(): any
    return require("../../scripts/handlers/services/detail/copy")
end

return {
    state = { command_text = "" },
    reset_on = { "value" },
    init = function(vm)
        vm.command_text = vm.props.value
    end,
    commands = {
        copy_value = function(_vm, value: any)
            copy().copy_value(value)
        end,
    },
}
