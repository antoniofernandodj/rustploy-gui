--!strict
--!nolint FunctionUnused
-- handlers/services/detail/shared_database.luau — servidor de banco
-- compartilhado (aba Databases). Parte de handlers/services/services.luau (a
-- fachada); as funções ficam em `M` (detail/hub.luau), a tabela única que os
-- consumidores e os testes enxergam.

local Stores = require("../../../infra/screen_stores")
local Common = require("common")
local State = require("../../../infra/state")
local SHAREABLE = Common.SHAREABLE
local M = require("hub")

-- Preenche service_can_share / service_shared e, se compartilhado, a aba
-- Databases: os databases dele e os projetos (para o <select>). O lado de quem
-- usa fica na tela do projeto
-- (docs/plano-banco-compartilhado-na-tela-do-projeto.md).
function M.load_shared_state(spec: any, service_id: string): ()
    local api = State.api
    M.shared_database_edit_reset()
    local kind = spec.product and string.lower(spec.product) or ""
    local can_share = SHAREABLE[kind] == true and spec.source.Compose ~= nil
    Stores.connection.set { service_can_share = can_share and true or false }
    local shared = can_share and spec.shared ~= nil
    Stores.connection_shared.set { service_shared = shared and true or false }
    Stores.databases.set {
        service_shared_databases = json.array({}),
        service_shared_databases_count = 0,
    }
    -- A aba Databases é só do servidor compartilhado; o lado de quem usa mora
    -- na tela do projeto (handlers/projects/project_databases.luau).
    Stores.service.set { service_databases_tab = shared and true or false }
    if not shared or not api then
        if Stores.navigation.tab == "databases" and not shared then
            Stores.navigation.set { tab = "general" }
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
    Stores.new_shared_database.set {
        service_shared_database_projects = json.array(projs),
    }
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
    Stores.databases.set("service_shared_databases", rows)
    Stores.databases.set { service_shared_databases_count = #rows }
end

function M.shared_database_edit_reset(): ()
    Stores.databases.set { shared_database_edit_id = "" }
    Stores.edit_shared_database.set { shared_database_edit_name = "" }
    Stores.databases.set {
        shared_database_edit_env = "",
        shared_database_edit_limit = "",
        shared_database_edit_timeout = "",
    }
end

return M
