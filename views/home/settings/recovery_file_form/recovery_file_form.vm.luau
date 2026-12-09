--!strict
return {
    state = { remote = "", branch = "", provider_id = "" },
    reset_on = { "saved_remote", "saved_branch", "saved_provider_id" },
    init = function(vm)
        vm.remote = tostring(vm.props.saved_remote or "")
        vm.branch = tostring(vm.props.saved_branch or "")
        vm.provider_id = tostring(vm.props.saved_provider_id or "")
    end,
    commands = {
        generate = function(vm)
            require("../../../scripts/handlers/settings/recovery_key").generate {
                remote = vm.remote,
                branch = vm.branch,
                provider_id = vm.provider_id,
            }
        end,
    },
}
