--!strict
--!nolint FunctionUnused
-- handlers/projects/project_databases.luau — aba "Bancos compartilhados" do
-- projeto (shell/project_databases.component.gv): os databases gerenciados que
-- o projeto usa, editar, remover e "usar um banco compartilhado". O database é
-- do PROJETO (a env var é do projeto), por isso mora aqui e não no serviço.
-- Ver docs/plano-banco-compartilhado-na-tela-do-projeto.md no agregador.

local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local format = require("../../presentation/format")

local M = {}

-- Semeia as chaves que a aba lê (antes do primeiro load).
function M.seed(): ()
    if Stores.project_services.project_databases_count == "" then
        Stores.project_services.set {
            project_databases = json.array({}),
            project_databases_count = 0,
        }
        Stores.project_databases.set {
            project_shared_servers = json.array({}),
        }
        Stores.project_services.set { project_shared_servers_count = 0 }
    end
end

-- Recarrega a lista do projeto aberto e os servidores que ele pode usar.
function M.load(): ()
    M.seed()
    local project_id = Stores.selection_project.selected_project_id or ""
    local servers = format.shared_server_options("", State.last_pairs)
    Stores.project_databases.set(
        "project_shared_servers",
        format.encode_array(servers)
    )
    Stores.project_services.set { project_shared_servers_count = #servers }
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
    Stores.project_services.set("project_databases", format.encode_array(rows))
    Stores.project_services.set { project_databases_count = #rows }
end

return M
