--!strict
-- handlers/shell/explorer_properties.luau — o diálogo Propriedades de um
-- projeto: descrição, variáveis, secrets e bancos. Reaproveita os editores da
-- tela do projeto, que trabalham sobre o projeto selecionado.

local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local Tree = require("../../presentation/explorer_tree")
local Time = require("../../presentation/time")
local ProjectDatabases = require("../projects/project_databases")
local ExplorerApi = require("explorer_api")
local Stream = require("stream")

local M = {}

type Pair = { label: string, value: string }

-- O resumo da aba Geral: quantos itens de cada tipo o projeto tem.
local function summary(node: Tree.Node): { Pair }
    local count: { [string]: number } = {}
    for _, child in ipairs(node.children) do
        count[child.kind] = (count[child.kind] or 0) + 1
    end
    local function total(kind: string): string
        return tostring(count[kind] or 0)
    end
    local pairs_shown: { Pair } = {
        { label = i18n.t("explorer.services"), value = total("service") },
        { label = i18n.t("explorer.jobs"), value = total("job") },
        {
            label = i18n.t("explorer.infra_links"),
            value = total("infra_link"),
        },
    }
    if node.kind == "project" then
        table.insert(pairs_shown, {
            label = i18n.t("explorer.environments"),
            value = total("environment"),
        })
    end
    if node.modified_at ~= "" then
        table.insert(pairs_shown, {
            label = i18n.t("explorer.created_at"),
            value = Time.date_day_month_hour_minute(node.modified_at),
        })
    end
    return pairs_shown
end

function M.open(node: Tree.Node): ()
    State.revealed_secrets = {}
    State.session.project_edit_pending = false
    Stores.selection_project.set("selected_project_id", node.ref)
    Stores.project_env.set { project_env_text_open = false }
    Stream.update_open_project()
    Stores.explorer.set {
        explorer_properties_name = node.name,
        explorer_properties_tab = "general",
        explorer_properties_kind = node.type_label,
        explorer_properties_summary = json.array(summary(node)),
        explorer_properties = node.path,
    }
end

function M.tab(name: string): ()
    Stores.explorer.set { explorer_properties_tab = name }
    if name == "databases" then
        ProjectDatabases.load()
    end
end

--- "Abrir": fecha o diálogo e entra no projeto.
function M.enter(): ()
    local path = Stores.explorer.explorer_properties
    M.close()
    ExplorerApi.get().navigate(path)
end

function M.close(): ()
    Stores.explorer.set { explorer_properties = "" }
    Stores.selection_project.set("selected_project_id", "")
    Stream.refresh_now()
    broadcast("server_changed")
end

return M
