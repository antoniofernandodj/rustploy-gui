--!strict
local Rows = require("../../scripts/handlers/projects/secret_rows")
local Secrets = require("../../scripts/handlers/projects/secrets")
local Services = require("../../scripts/handlers/services/services")
local Job = require("../../scripts/handlers/jobs/job_env_core")

return {
    state = { typed = "", saved_name = "", owner_scope = "" },
    reset_on = { "secret", "revision" },
    init = function(vm)
        vm.saved_name = vm.props.secret
        vm.owner_scope = vm.props.scope
        vm.typed = Rows.draft(vm.props.scope, vm.props.secret)
    end,
    commands = {
        change = function(vm, value: string)
            vm.typed = value
            if vm.owner_scope == "project" then
                Secrets.secret_name_change(vm.saved_name, value)
            elseif vm.owner_scope == "service" then
                Services.secret_name_change(vm.saved_name, value)
            else
                Job.secret_name_change(vm.saved_name, value)
            end
        end,
    },
}
