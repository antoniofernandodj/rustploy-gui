--!strict
-- databases.vm.luau — os botões da tela; a lógica está nos handlers.

local H = {}

local function copy(): any
    return require("../../scripts/handlers/services/detail/copy")
end

local Mod = require("../../scripts/handlers/services/services")
local Helpers = require("../../scripts/support/helpers")
local State = require("../../scripts/infra/state")

-- A linha (servidor ou consumidor) com esse id, das duas listas da aba.
function H.shared_database_row(shared_database_id: string): any
    for _, key in ipairs({ "service_shared_databases" }) do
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
function H.shared_database_edit(shared_database_id: string): ()
    local row = H.shared_database_row(shared_database_id)
    if not row then
        return
    end
    Mod.shared_database_edit_reset()
    ctx.shared_database_edit_id = row.id
    ctx.shared_database_edit_session = (
        tonumber(ctx.shared_database_edit_session) or 0
    ) + 1
    ctx.shared_database_edit_name = row.name
    ctx.shared_database_edit_env = row.env_var or ""
    ctx.shared_database_edit_limit = row.limit or ""
    ctx.shared_database_edit_timeout = row.timeout or ""
end

function H.shared_database_show(shared_database_id: string): ()
    local row = H.shared_database_row(shared_database_id)
    if row then
        ctx.shared_database_url = row.url
        ctx.shared_database_url_short = row.name .. " → " .. row.env_var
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
        ctx.shared_database_url = ""
        Mod.fetch_service_detail(ctx.selected_service)
    else
        toast {
            message = tostring(managed_database_delete_response),
            kind = "error",
        }
    end
end

return {
    state = {},
    commands = {
        copy_ctx = function(_vm, arg: any)
            copy().copy_ctx(arg)
        end,
        shared_database_edit = function(_vm, arg: any)
            H.shared_database_edit(arg)
        end,
        shared_database_show = function(_vm, arg: any)
            H.shared_database_show(arg)
        end,
        shared_database_delete = function(_vm, arg: any)
            H.shared_database_delete(arg)
        end,
    },
}
