--!strict
local Stores = require("../../scripts/infra/screen_stores")
local H = {}

local Mod = require("../../scripts/handlers/services/services")
local State = require("../../scripts/infra/state")
local Helpers = require("../../scripts/support/helpers")

function H.shared_database_edit_cancel(): ()
    Mod.shared_database_edit_reset()
end

-- Grava: env var (renomeia sem perder o valor) e limites. Limite vazio = sem
-- limite (a chave some do JSON e o daemon lê None).
-- O que o comando junta do `vm` para gravar.
type Form = {
    env_var: string,
    limit: string,
    timeout: string,
    overwrite: boolean,
    skip_env: boolean,
}

function H.update_shared_database(form: Form): ()
    local api = State.api
    if not api or Stores.databases.shared_database_edit_id == "" then
        return
    end
    local update_ok, update_response = api:rpc_checked {
        ManagedDatabaseUpdate = {
            id = Stores.databases.shared_database_edit_id,
            env_var = Helpers.trim(form.env_var),
            overwrite_env = form.overwrite,
            skip_env = form.skip_env,
            connection_limit = tonumber(Helpers.trim(form.limit)),
            statement_timeout_ms = tonumber(Helpers.trim(form.timeout)),
        },
    }
    if update_ok then
        toast { message = i18n.tr("Database atualizado"), kind = "success" }
        Mod.shared_database_edit_reset()
        Mod.fetch_service_detail(Stores.selection_service.selected_service)
    else
        toast { message = tostring(update_response), kind = "error" }
    end
end

return {
    store = Stores.edit_shared_database,
    state = {
        env_var = "",
        limit = "",
        timeout = "",
        overwrite = false,
        skip_env = false,
    },
    reset_on = { "session" },

    init = function(vm: ServiceEditSharedDatabaseVm)
        vm.env_var = tostring(vm.props.saved_env or "")
        vm.limit = tostring(vm.props.saved_limit or "")
        vm.timeout = tostring(vm.props.saved_timeout or "")
    end,

    commands = {
        shared_database_edit_cancel = function(
            _vm: ServiceEditSharedDatabaseVm
        )
            H.shared_database_edit_cancel()
        end,
        save = function(vm: ServiceEditSharedDatabaseVm)
            H.update_shared_database {
                env_var = vm.env_var,
                limit = tostring(vm.limit),
                timeout = tostring(vm.timeout),
                overwrite = vm.overwrite,
                skip_env = vm.skip_env,
            }
        end,
    },
}
