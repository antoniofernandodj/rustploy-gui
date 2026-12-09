--!strict
return {
    state = {
        name = "",
        project = "",
        env_var = "",
        limit = "",
        timeout = "",
        overwrite = false,
        skip_env = false,
    },
    reset_on = { "service_id" },

    commands = {
        create = function(vm)
            local created =
                require("../../scripts/handlers/services/services").create_shared_database {
                    name = vm.name,
                    project = vm.project,
                    env_var = vm.env_var,
                    limit = tostring(vm.limit),
                    timeout = tostring(vm.timeout),
                    overwrite = vm.overwrite,
                    skip_env = vm.skip_env,
                }
            if created then
                vm:reset("name")
            end
        end,
    },
}
