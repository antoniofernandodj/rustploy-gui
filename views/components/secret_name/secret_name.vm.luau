--!strict
local Stores = require("../../scripts/infra/screen_stores")
local H = {}
local Mod = require("../../scripts/handlers/services/services")

local Rows = require("../../scripts/handlers/projects/secret_rows")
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
            local project_id = Stores.selection_project.selected_project_id
                or ""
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

-- O nome de um secret do SERVIÇO aberto, editado no lugar
-- (handlers/projects/secret_rows.luau): renomeia meio segundo depois da última
-- tecla, como o título do serviço.
function H.service_secret_name_change(name: string, value: string): ()
    SecretRows.change(
        "service",
        name,
        value,
        function(from: string, to: string): boolean
            local service_id = Stores.selection_service.selected_service or ""
            local project_id = Stores.service.service_project_id or ""
            local api = State.api
            if service_id == "" or project_id == "" or not api then
                return false
            end
            local rename_ok, rename_response = api:rpc_checked {
                SecretRename = {
                    project_id = project_id,
                    service_id = service_id,
                    from = from,
                    to = to,
                },
            }
            if not rename_ok then
                toast { message = tostring(rename_response), kind = "error" }
                return false
            end
            Mod.fetch_service_detail(service_id)
            return true
        end
    )
end

return {
    state = { typed = "", saved_name = "", owner_scope = "" },
    reset_on = { "secret", "revision" },
    init = function(vm: ComponentsSecretNameVm)
        vm.saved_name = vm.props.secret
        vm.owner_scope = vm.props.scope
        vm.typed = Rows.draft(vm.props.scope, vm.props.secret)
    end,
    commands = {
        change = function(vm: ComponentsSecretNameVm, value: string)
            vm.typed = value
            if vm.owner_scope == "project" then
                H.secret_name_change(vm.saved_name, value)
            elseif vm.owner_scope == "service" then
                H.service_secret_name_change(vm.saved_name, value)
            else
                Job.secret_name_change(vm.saved_name, value)
            end
        end,
    },
}
