--!strict
return {
    state = { mode = "off", remote = "", branch = "main", provider_id = "" },
    reset_on = {
        "saved_mode",
        "saved_remote",
        "saved_branch",
        "saved_provider_id",
    },
    init = function(vm)
        vm.mode = tostring(vm.props.saved_mode or "off")
        vm.remote = tostring(vm.props.saved_remote or "")
        vm.branch = tostring(vm.props.saved_branch or "main")
        vm.provider_id = tostring(vm.props.saved_provider_id or "")
    end,
    commands = {
        save = function(vm)
            require("../../../scripts/handlers/settings/state_git").save {
                mode = vm.mode,
                remote = vm.remote,
                branch = vm.branch,
                provider_id = vm.provider_id,
            }
        end,
    },
}
