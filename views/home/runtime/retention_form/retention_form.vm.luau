--!strict
return {
    state = {
        enabled = false,
        keep_last = "10",
    },
    reset_on = { "saved_enabled", "saved_keep_last" },

    init = function(vm)
        vm.enabled = vm.props.saved_enabled == true
        local saved = tostring(vm.props.saved_keep_last or "")
        vm.keep_last = if saved == "" then "10" else saved
    end,

    commands = {
        save = function(vm)
            require("../../../scripts/handlers/platform/registry").save_retention(
                vm.enabled,
                tostring(vm.keep_last)
            )
        end,
    },
}
