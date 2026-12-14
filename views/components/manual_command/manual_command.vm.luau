--!strict
local function copy()
    return require("../../scripts/handlers/services/detail/copy")
end

return {
    state = { command_text = "" },
    reset_on = { "value" },
    init = function(vm: ComponentsManualCommandVm)
        vm.command_text = vm.props.value
    end,
    commands = {
        copy_value = function(_vm: ComponentsManualCommandVm, value: string)
            copy().copy_value(value)
        end,
    },
}
