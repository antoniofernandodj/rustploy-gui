--!strict
--!nolint FunctionUnused
-- handlers/services/detail/shared_database.luau — servidor de banco compartilhado (aba Databases).
-- Parte de handlers/services/services.luau (a fachada); as funções ficam em `M`
-- (detail/hub.luau), a tabela única que os consumidores e os testes enxergam.

local Screens = require("../../../infra/screen_stores")
local Common = require("common")
local State = require("../../../infra/state")
local SHAREABLE = Common.SHAREABLE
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
    Screens.connection.service_can_share = can_share and true or false
    local shared = can_share and spec.shared ~= nil
    Screens.connection_shared.service_shared = shared and true or false
    ctx.service_shared_databases = json.array({})
    Screens.databases.service_shared_databases_count = 0
    -- A aba Databases é só do servidor compartilhado; o lado de quem usa mora na
    -- tela do projeto (handlers/projects/project_databases.luau).
    Screens.service.service_databases_tab = shared and true or false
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
    Screens.databases.service_shared_databases_count = #rows
end

function M.shared_database_edit_reset(): ()
    Screens.databases.shared_database_edit_id = ""
    Screens.edit_shared_database.shared_database_edit_name = ""
    Screens.databases.shared_database_edit_env = ""
    Screens.databases.shared_database_edit_limit = ""
    Screens.databases.shared_database_edit_timeout = ""
end

return M
