--!strict
--!nolint FunctionUnused
-- handlers/project_databases.luau — aba "Bancos compartilhados" do projeto
-- (shell/project_databases.component.gv): os databases gerenciados que o
-- projeto usa, editar, remover e "usar um banco compartilhado". O database é
-- do PROJETO (a env var é do projeto), por isso mora aqui e não no serviço.
-- Ver docs/plano-banco-compartilhado-na-tela-do-projeto.md no agregador.

local State = require("../state")
local Helpers = require("../helpers")
local format = require("../format")

local M = {}

local function reset_edit(): ()
    ctx.project_database_edit_id = ""
    ctx.project_database_edit_name = ""
    ctx.project_database_edit_env = ""
    ctx.project_database_edit_limit = ""
    ctx.project_database_edit_timeout = ""
    ctx.project_database_edit_overwrite = false
    ctx.project_database_edit_skip_env = false
end

local function reset_form(): ()
    ctx.project_form_database_server = ""
    ctx.project_form_database_name = ""
    ctx.project_form_database_env = ""
    ctx.project_form_database_limit = ""
    ctx.project_form_database_timeout = ""
    ctx.project_form_database_overwrite = false
    ctx.project_form_database_skip_env = false
end

-- Semeia as chaves que a aba lê (antes do primeiro load).
function M.seed(): ()
    if ctx.project_databases == nil then
        ctx.project_databases = json.array({})
        ctx.project_databases_count = 0
        ctx.project_shared_servers = json.array({})
        ctx.project_shared_servers_count = 0
        ctx.project_database_url = ""
        ctx.project_database_url_short = ""
        reset_edit()
        reset_form()
    end
end

-- Recarrega a lista do projeto aberto e os servidores que ele pode usar.
function M.load(): ()
    M.seed()
    local project_id = ctx.selected_project_id or ""
    local servers = format.shared_server_options("", State.last_pairs)
    ctx.project_shared_servers = format.encode_array(servers)
    ctx.project_shared_servers_count = #servers
    local api = State.api
    if not api or project_id == "" then
        return
    end
    local all_ok, all_response = api:rpc("ManagedDatabaseListAll")
    local rows = format.consumer_database_rows(
        project_id,
        all_ok and all_response.ManagedDatabases or {},
        State.last_pairs
    )
    ctx.project_databases = format.encode_array(rows)
    ctx.project_databases_count = #rows
end

local function row_by_id(database_id: string): any
    local _, list = Helpers.decode_list(ctx.project_databases)
    for _, row in ipairs(list) do
        if row.id == database_id then
            return row
        end
    end
    return nil
end

function project_database_show(database_id: string): ()
    local row = row_by_id(database_id)
    if row then
        ctx.project_database_url = row.url
        ctx.project_database_url_short = row.name .. " → " .. row.env_var
    end
end

function project_database_edit(database_id: string): ()
    local row = row_by_id(database_id)
    if not row then
        return
    end
    reset_edit()
    ctx.project_database_edit_id = row.id
    ctx.project_database_edit_name = row.name
    ctx.project_database_edit_env = row.env_var or ""
    ctx.project_database_edit_limit = row.limit or ""
    ctx.project_database_edit_timeout = row.timeout or ""
end

function project_database_edit_cancel(): ()
    reset_edit()
end

-- Limite/timeout vazio = sem limite (a chave some do JSON e o daemon lê None).
function project_database_edit_save(): ()
    local api = State.api
    if not api or ctx.project_database_edit_id == "" then
        return
    end
    local ok, response = api:rpc_checked {
        ManagedDatabaseUpdate = {
            id = ctx.project_database_edit_id,
            env_var = Helpers.trim(ctx.project_database_edit_env),
            overwrite_env = Helpers.is_true(
                ctx.project_database_edit_overwrite
            ),
            skip_env = Helpers.is_true(ctx.project_database_edit_skip_env),
            connection_limit = tonumber(
                Helpers.trim(ctx.project_database_edit_limit)
            ),
            statement_timeout_ms = tonumber(
                Helpers.trim(ctx.project_database_edit_timeout)
            ),
        },
    }
    if ok then
        toast { message = i18n.tr("Database atualizado"), kind = "success" }
        reset_edit()
        M.load()
    else
        toast { message = tostring(response), kind = "error" }
    end
end

function project_database_use(): ()
    local api = State.api
    local name = Helpers.trim(ctx.project_form_database_name)
    if not api or name == "" or ctx.project_form_database_server == "" then
        toast {
            message = i18n.tr("Escolha o servidor e o nome do database"),
            kind = "warning",
        }
        return
    end
    local ok, response = api:rpc_checked {
        ManagedDatabaseCreate = {
            server_service_id = ctx.project_form_database_server,
            project_id = ctx.selected_project_id,
            name = name,
            env_var = Helpers.trim(ctx.project_form_database_env),
            overwrite_env = Helpers.is_true(
                ctx.project_form_database_overwrite
            ),
            skip_env = Helpers.is_true(ctx.project_form_database_skip_env),
            connection_limit = tonumber(
                Helpers.trim(ctx.project_form_database_limit)
            ),
            statement_timeout_ms = tonumber(
                Helpers.trim(ctx.project_form_database_timeout)
            ),
        },
    }
    if ok then
        toast { message = i18n.tr("Database criado"), kind = "success" }
        reset_form()
        M.load()
    else
        toast { message = tostring(response), kind = "error" }
    end
end

function project_database_delete(database_id: string): ()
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
    local ok, response = State.api:rpc_checked {
        ManagedDatabaseDelete = { id = database_id },
    }
    if ok then
        ctx.project_database_url = ""
        reset_edit()
        M.load()
    else
        toast { message = tostring(response), kind = "error" }
    end
end

return M
