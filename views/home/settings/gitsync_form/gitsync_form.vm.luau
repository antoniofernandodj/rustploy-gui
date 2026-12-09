--!strict
local function state_git(): any
    return require("../../../scripts/handlers/settings/state_git")
end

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
        state_git_clear = function(_vm)
            state_git().state_git_clear()
        end,
        state_git_sync_now = function(_vm)
            state_git().state_git_sync_now()
        end,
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
