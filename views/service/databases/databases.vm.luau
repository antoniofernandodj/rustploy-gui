--!strict
-- databases.vm.luau — os botões da tela; a lógica está nos handlers.

local Stores = require("../../scripts/infra/screen_stores")
local H = {}

local function copy()
    return require("../../scripts/handlers/services/detail/copy")
end

local Mod = require("../../scripts/handlers/services/services")
local Helpers = require("../../scripts/support/helpers")
local State = require("../../scripts/infra/state")

-- A linha (servidor ou consumidor) com esse id, das duas listas da aba.
-- Uma linha das listas da aba (presentation/service_detail).
type Row = {
    id: string,
    name: string,
    env_var: string,
    url: string,
    limit: string,
    timeout: string,
}

function H.shared_database_row(shared_database_id: string): Row?
    local _, list =
        Helpers.decode_list(Stores.databases.service_shared_databases)
    for _, row in ipairs(list) do
        if row.id == shared_database_id then
            return row
        end
    end
    return nil
end

-- Abre o formulário de edição com os valores atuais (nas duas pontas).
function H.shared_database_edit(
    vm: ServiceDatabasesVm,
    shared_database_id: string
): ()
    local row = H.shared_database_row(shared_database_id)
    if not row then
        return
    end
    Mod.shared_database_edit_reset()
    Stores.databases.set("shared_database_edit_id", row.id)
    vm.edit_session += 1
    Stores.edit_shared_database.set("shared_database_edit_name", row.name)
    Stores.databases.set {
        shared_database_edit_env = row.env_var or "",
        shared_database_edit_limit = row.limit or "",
        shared_database_edit_timeout = row.timeout or "",
    }
end

function H.shared_database_show(shared_database_id: string): ()
    local row = H.shared_database_row(shared_database_id)
    if row then
        Stores.databases.set("shared_database_url", row.url)
        Stores.databases.set {
            shared_database_url_short = row.name .. " → " .. row.env_var,
        }
    end
end

function H.shared_database_delete(shared_database_id: string): ()
    local confirmed = confirm {
        title = i18n.tr("Remover database?"),
        message = i18n.tr(
            "O database e o usuário são apagados do servidor, com todos os "
                .. "dados. Ação irreversível."
        ),
        confirm_label = i18n.tr("Remover"),
        destructive = true,
    }
    local api = State.api
    if not confirmed or not api then
        return
    end
    local managed_database_delete_ok, managed_database_delete_response =
        api:rpc_checked {
            ManagedDatabaseDelete = { id = shared_database_id },
        }
    if managed_database_delete_ok then
        Stores.databases.set { shared_database_url = "" }
        Mod.fetch_service_detail(Stores.selection_service.selected_service)
    else
        toast {
            message = tostring(managed_database_delete_response),
            kind = "error",
        }
    end
end

return {
    store = Stores.of(
        Stores.connection_shared,
        Stores.databases,
        Stores.selection_service
    ),
    state = { edit_session = 0 },
    commands = {
        copy_value = function(_vm: ServiceDatabasesVm, value: string)
            copy().copy_value(value)
        end,
        shared_database_edit = function(vm: ServiceDatabasesVm, arg: string)
            H.shared_database_edit(vm, arg)
        end,
        shared_database_show = function(_vm: ServiceDatabasesVm, arg: string)
            H.shared_database_show(arg)
        end,
        shared_database_delete = function(
            _vm: ServiceDatabasesVm,
            arg: string
        )
            H.shared_database_delete(arg)
        end,
    },
}
