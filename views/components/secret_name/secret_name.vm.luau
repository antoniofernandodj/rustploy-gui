--!strict
local H = {}

local Rows = require("../../scripts/handlers/projects/secret_rows")
local Services = require("../../scripts/handlers/services/services")
local Job = require("../../scripts/handlers/jobs/job_env_core")

local State = require("../../scripts/infra/state")
local Stream = require("../../scripts/handlers/shell/stream")
local SecretRows = require("../../scripts/handlers/projects/secret_rows")

function H.secret_name_change(name: string, value: string): ()
    SecretRows.change(
        "project",
        name,
        value,
        function(from: string, to: string): boolean
            local project_id = ctx.selected_project_id or ""
            local api = State.api
            if project_id == "" or not api then
                return false
            end
            local rename_ok, rename_response = api:rpc_checked {
                SecretRename = {
                    project_id = project_id,
                    from = from,
                    to = to,
                },
            }
            if not rename_ok then
                toast { message = tostring(rename_response), kind = "error" }
                return false
            end
            Stream.refresh_now()
            return true
        end
    )
end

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
                H.secret_name_change(vm.saved_name, value)
            elseif vm.owner_scope == "service" then
                Services.secret_name_change(vm.saved_name, value)
            else
                Job.secret_name_change(vm.saved_name, value)
            end
        end,
    },
}
