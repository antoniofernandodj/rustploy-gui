--!strict
local function shared_database(): any
    return require("../../scripts/handlers/services/detail/shared_database")
end

return {
    state = {
        env_var = "",
        limit = "",
        timeout = "",
        overwrite = false,
        skip_env = false,
    },
    reset_on = { "session" },

    init = function(vm)
        vm.env_var = tostring(vm.props.saved_env or "")
        vm.limit = tostring(vm.props.saved_limit or "")
        vm.timeout = tostring(vm.props.saved_timeout or "")
    end,

    commands = {
        shared_database_edit_cancel = function(_vm)
            shared_database().shared_database_edit_cancel()
        end,
        save = function(vm)
            require("../../scripts/handlers/services/services").update_shared_database {
                env_var = vm.env_var,
                limit = tostring(vm.limit),
                timeout = tostring(vm.timeout),
                overwrite = vm.overwrite,
                skip_env = vm.skip_env,
            }
        end,
    },
}
