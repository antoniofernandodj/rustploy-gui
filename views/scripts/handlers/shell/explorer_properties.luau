--!strict
-- handlers/shell/explorer_properties.luau — o diálogo Propriedades de um
-- projeto: descrição, variáveis, secrets e bancos. Reaproveita os editores da
-- tela do projeto, que trabalham sobre o projeto selecionado.

local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local Tree = require("../../presentation/explorer_tree")
local ProjectDatabases = require("../projects/project_databases")
local Stream = require("stream")

local M = {}

function M.open(node: Tree.Node): ()
    State.revealed_secrets = {}
    State.session.project_edit_pending = false
    Stores.selection_project.set("selected_project_id", node.ref)
    Stores.project_env.set { project_env_text_open = false }
    Stream.update_open_project()
    Stores.explorer.set {
        explorer_properties_name = node.name,
        explorer_properties_tab = "general",
        explorer_properties = node.path,
    }
end

function M.tab(name: string): ()
    Stores.explorer.set { explorer_properties_tab = name }
    if name == "databases" then
        ProjectDatabases.load()
    end
end

function M.close(): ()
    Stores.explorer.set { explorer_properties = "" }
    Stores.selection_project.set("selected_project_id", "")
    Stream.refresh_now()
    broadcast("server_changed")
end

return M
