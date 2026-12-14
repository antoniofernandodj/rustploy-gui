--!strict
local Stores = require("../../scripts/infra/screen_stores")
local H = {}

local Mod = require("../../scripts/handlers/services/services")
local State = require("../../scripts/infra/state")
local Helpers = require("../../scripts/support/helpers")

-- O que o comando junta do `vm` para gravar.
type Form = {
    name: string,
    project: string,
    env_var: string,
    limit: string,
    timeout: string,
    overwrite: boolean,
    skip_env: boolean,
}

function H.create_shared_database(form: Form): boolean
    local api = State.api
    if not api then
        return false
    end
    local name = Helpers.trim(form.name)
    if name == "" or form.project == "" then
        toast {
            message = i18n.tr("Informe o nome e o projeto consumidor"),
            kind = "warning",
        }
        return false
    end
    local create_request = {
        server_service_id = Stores.selection_service.selected_service,
        project_id = form.project,
        name = name,
        env_var = Helpers.trim(form.env_var),
        overwrite_env = form.overwrite,
        skip_env = form.skip_env,
        connection_limit = tonumber(Helpers.trim(form.limit)),
        statement_timeout_ms = tonumber(Helpers.trim(form.timeout)),
    }
    Stores.advanced_shared_2.set {
        service_action_message = i18n.tr("criando database…"),
    }
    local managed_database_create_ok, managed_database_create_response =
        api:rpc_checked { ManagedDatabaseCreate = create_request }
    if managed_database_create_ok then
        toast { message = i18n.tr("Database criado"), kind = "success" }
        Stores.advanced_shared_2.set {
            service_action_message = i18n.tr("database criado"),
        }
        Mod.fetch_service_detail(Stores.selection_service.selected_service)
        return true
    else
        Stores.advanced_shared_2.set {
            service_action_message = i18n.tr("erro: ")
                .. managed_database_create_response,
        }
        toast {
            message = tostring(managed_database_create_response),
            kind = "error",
        }
        return false
    end
end

return {
    store = Stores.of(Stores.advanced_shared_2, Stores.new_shared_database),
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
        create = function(vm: ServiceNewSharedDatabaseVm)
            local created = H.create_shared_database {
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
