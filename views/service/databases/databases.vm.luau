--!strict
-- databases.vm.luau — os botões da tela; a lógica está nos handlers.

local Screens = require("../../scripts/infra/screen_stores")
local H = {}

local function copy(): any
    return require("../../scripts/handlers/services/detail/copy")
end

local Mod = require("../../scripts/handlers/services/services")
local Helpers = require("../../scripts/support/helpers")
local State = require("../../scripts/infra/state")

-- A linha (servidor ou consumidor) com esse id, das duas listas da aba.
function H.shared_database_row(shared_database_id: string): any
    for _, key in ipairs({ "store.databases.service_shared_databases" }) do
        local _, list = Helpers.decode_list(ctx[key])
        for _, row in ipairs(list) do
            if row.id == shared_database_id then
                return row
            end
        end
    end
    return nil
end

-- Abre o formulário de edição com os valores atuais (nas duas pontas).
function H.shared_database_edit(vm: any, shared_database_id: string): ()
    local row = H.shared_database_row(shared_database_id)
    if not row then
        return
    end
    Mod.shared_database_edit_reset()
    Screens.databases.shared_database_edit_id = row.id
    vm.edit_session += 1
    Screens.edit_shared_database.shared_database_edit_name = row.name
    Screens.databases.shared_database_edit_env = row.env_var or ""
    Screens.databases.shared_database_edit_limit = row.limit or ""
    Screens.databases.shared_database_edit_timeout = row.timeout or ""
end

function H.shared_database_show(shared_database_id: string): ()
    local row = H.shared_database_row(shared_database_id)
    if row then
        Screens.databases.shared_database_url = row.url
        Screens.databases.shared_database_url_short = row.name .. " → " .. row.env_var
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
    if not confirmed then
        return
    end
    local managed_database_delete_ok, managed_database_delete_response =
        State.api:rpc_checked {
            ManagedDatabaseDelete = { id = shared_database_id },
        }
    if managed_database_delete_ok then
        Screens.databases.shared_database_url = ""
        Mod.fetch_service_detail(Screens.selection_service.selected_service)
    else
        toast {
            message = tostring(managed_database_delete_response),
            kind = "error",
        }
    end
end

return {
    store = { Screens.connection_shared, Screens.databases, Screens.selection_service },
    state = { edit_session = 0 },
    commands = {
        copy_ctx = function(_vm, arg: any)
            copy().copy_ctx(arg)
        end,
        shared_database_edit = function(vm, arg: any)
            H.shared_database_edit(vm, arg)
        end,
        shared_database_show = function(_vm, arg: any)
            H.shared_database_show(arg)
        end,
        shared_database_delete = function(_vm, arg: any)
            H.shared_database_delete(arg)
        end,
    },
}
