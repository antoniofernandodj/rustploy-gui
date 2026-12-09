--!strict
--!nolint FunctionUnused
-- handlers/services/detail/shared_database.luau — servidor de banco compartilhado (aba Databases).
-- Parte de handlers/services/services.luau (a fachada); as funções ficam em `M`
-- (detail/hub.luau), a tabela única que os consumidores e os testes enxergam.

local Common = require("common")
local State = require("../../../infra/state")
local Helpers = require("../../../support/helpers")
local SHAREABLE = Common.SHAREABLE
local with_spec = require("spec_mutation").with_spec
local M = require("hub")

-- Preenche service_can_share / service_shared e, se compartilhado, a aba
-- Databases: os databases dele e os projetos (para o <select>). O lado de quem
-- usa fica na tela do projeto (docs/plano-banco-compartilhado-na-tela-do-projeto.md).
function M.load_shared_state(spec: any, service_id: string): ()
    local api = State.api
    for _, key in ipairs({ "shared_database_url", "shared_database_url_short" }) do
        if ctx[key] == nil then
            ctx[key] = ""
        end
    end
    if ctx.service_shared_database_projects == nil then
        ctx.service_shared_database_projects = json.array({})
    end
    M.shared_database_edit_reset()
    local kind = spec.product and string.lower(spec.product) or ""
    local can_share = SHAREABLE[kind] == true and spec.source.Compose ~= nil
    ctx.service_can_share = can_share and true or false
    local shared = can_share and spec.shared ~= nil
    ctx.service_shared = shared and true or false
    ctx.service_shared_databases = json.array({})
    ctx.service_shared_databases_count = 0
    -- A aba Databases é só do servidor compartilhado; o lado de quem usa mora na
    -- tela do projeto (handlers/projects/project_databases.luau).
    ctx.service_databases_tab = shared and true or false
    if not shared or not api then
        if ctx.tab == "databases" and not shared then
            ctx.tab = "general"
        end
        return
    end
    local project_list_ok, project_list_response = api:rpc("ProjectList")
    local names = {}
    local projs = {}
    if project_list_ok and project_list_response.Projects then
        for _, project in ipairs(project_list_response.Projects) do
            names[project.id] = project.name
            table.insert(projs, { id = project.id, name = project.name })
        end
    end
    ctx.service_shared_database_projects = json.array(projs)
    local managed_database_list_ok, managed_database_list_response =
        api:rpc { ManagedDatabaseList = { server_service_id = service_id } }
    local rows = {}
    if
        managed_database_list_ok
        and managed_database_list_response.ManagedDatabases
    then
        for _, managed_database in
            ipairs(managed_database_list_response.ManagedDatabases)
        do
            table.insert(rows, {
                id = managed_database.id,
                name = managed_database.name,
                project = names[managed_database.project_id]
                    or managed_database.project_id,
                env_var = managed_database.env_var,
                url = managed_database.connection_url,
                limit = managed_database.connection_limit
                        and tostring(managed_database.connection_limit)
                    or "",
                timeout = managed_database.statement_timeout_ms
                        and tostring(managed_database.statement_timeout_ms)
                    or "",
            })
        end
    end
    ctx.service_shared_databases = rows
    ctx.service_shared_databases_count = #rows
end

-- A linha (servidor ou consumidor) com esse id, das duas listas da aba.
local function shared_database_row(shared_database_id: string): any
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

function M.shared_database_edit_reset(): ()
    ctx.shared_database_edit_id = ""
    ctx.shared_database_edit_name = ""
    ctx.shared_database_edit_env = ""
    ctx.shared_database_edit_limit = ""
    ctx.shared_database_edit_timeout = ""
end

-- Abre o formulário de edição com os valores atuais (nas duas pontas).
function M.shared_database_edit(shared_database_id: string): ()
    local row = shared_database_row(shared_database_id)
    if not row then
        return
    end
    M.shared_database_edit_reset()
    ctx.shared_database_edit_id = row.id
    ctx.shared_database_edit_session = (
        tonumber(ctx.shared_database_edit_session) or 0
    ) + 1
    ctx.shared_database_edit_name = row.name
    ctx.shared_database_edit_env = row.env_var or ""
    ctx.shared_database_edit_limit = row.limit or ""
    ctx.shared_database_edit_timeout = row.timeout or ""
end

function M.shared_database_edit_cancel(): ()
    M.shared_database_edit_reset()
end

-- Grava: env var (renomeia sem perder o valor) e limites. Limite vazio = sem
-- limite (a chave some do JSON e o daemon lê None).
function M.update_shared_database(form: any): ()
    local api = State.api
    if not api or ctx.shared_database_edit_id == "" then
        return
    end
    local update_ok, update_response = api:rpc_checked {
        ManagedDatabaseUpdate = {
            id = ctx.shared_database_edit_id,
            env_var = Helpers.trim(form.env_var),
            overwrite_env = form.overwrite,
            skip_env = form.skip_env,
            connection_limit = tonumber(Helpers.trim(form.limit)),
            statement_timeout_ms = tonumber(Helpers.trim(form.timeout)),
        },
    }
    if update_ok then
        toast { message = i18n.tr("Database atualizado"), kind = "success" }
        M.shared_database_edit_reset()
        M.fetch_service_detail(ctx.selected_service)
    else
        toast { message = tostring(update_response), kind = "error" }
    end
end

function M.shared_enable(): ()
    with_spec(function(spec: any): ()
        spec.shared = {}
    end)
end

function M.shared_disable(): ()
    if
        tonumber(ctx.service_shared_databases_count)
        and tonumber(ctx.service_shared_databases_count) > 0
    then
        toast {
            message = i18n.tr(
                "Remova os databases deste servidor antes de deixar de "
                    .. "compartilhar"
            ),
            kind = "warning",
        }
        return
    end
    with_spec(function(spec: any): ()
        spec.shared = nil
    end)
end

function M.shared_database_show(shared_database_id: string): ()
    local row = shared_database_row(shared_database_id)
    if row then
        ctx.shared_database_url = row.url
        ctx.shared_database_url_short = row.name .. " → " .. row.env_var
    end
end

function M.create_shared_database(form: any): boolean
    local api = State.api
    local name = Helpers.trim(form.name)
    if name == "" or form.project == "" then
        toast {
            message = i18n.tr("Informe o nome e o projeto consumidor"),
            kind = "warning",
        }
        return false
    end
    local create_request = {
        server_service_id = ctx.selected_service,
        project_id = form.project,
        name = name,
        env_var = Helpers.trim(form.env_var),
        overwrite_env = form.overwrite,
        skip_env = form.skip_env,
        connection_limit = tonumber(Helpers.trim(form.limit)),
        statement_timeout_ms = tonumber(Helpers.trim(form.timeout)),
    }
    ctx.service_action_message = i18n.tr("criando database…")
    local managed_database_create_ok, managed_database_create_response =
        api:rpc_checked { ManagedDatabaseCreate = create_request }
    if managed_database_create_ok then
        toast { message = i18n.tr("Database criado"), kind = "success" }
        ctx.service_action_message = i18n.tr("database criado")
        M.fetch_service_detail(ctx.selected_service)
        return true
    else
        ctx.service_action_message = i18n.tr("erro: ")
            .. managed_database_create_response
        toast {
            message = tostring(managed_database_create_response),
            kind = "error",
        }
        return false
    end
end

function M.shared_database_delete(shared_database_id: string): ()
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
        M.fetch_service_detail(ctx.selected_service)
    else
        toast {
            message = tostring(managed_database_delete_response),
            kind = "error",
        }
    end
end

return M
