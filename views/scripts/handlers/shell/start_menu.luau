--!strict
-- handlers/shell/start_menu.luau — o menu Iniciar: os aplicativos e a busca,
-- que acha projetos, serviços, jobs, itens da Infra, aplicativos e "Parar
-- tudo".

local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local Helpers = require("../../support/helpers")
local InfraStore = require("../../domain/infra_store")
local Infra = require("../../presentation/infra_view")
local Search = require("../../presentation/explorer_search")
local Tree = require("../../presentation/explorer_tree")
local StopAll = require("../services/stop_all")
local MiniApps = require("mini_apps")

local M = {}

-- Um aplicativo do menu; `tone` é a cor do ícone.
type App = { view: string, label: string, icon: string, tone: string }

type Result = {
    position: number,
    name: string,
    detail: string,
    icon: string,
    -- O que o Enter abre.
    first: boolean,
    -- O que abre: `app|visão`, `node|tipo|id` ou `stop_all`.
    target: string,
}

local LIMIT = 8

local function icon_path(name: string): string
    return "assets/icons/" .. name .. ".svg"
end

local function app(
    view: string,
    label: string,
    icon: string,
    tone: string
): App
    return { view = view, label = label, icon = icon_path(icon), tone = tone }
end

-- Funções, e não tabelas: o texto muda com o idioma.
local function apps(): { App }
    return json.array {
        app(
            "explorer",
            i18n.t("desktop.menu_explorer"),
            "ex-folder-open",
            "blue"
        ),
        app("running", i18n.t("desktop.menu_running"), "ex-activity", "green"),
        app(
            "deployments",
            i18n.t("desktop.menu_deployments"),
            "rocket",
            "blue"
        ),
        app(
            "deploy_engine",
            i18n.t("desktop.menu_engine"),
            "ex-layers",
            "yellow"
        ),
        app("monitoring", i18n.t("desktop.menu_monitoring"), "chart", "gray"),
        app("schedules", i18n.t("desktop.menu_jobs"), "ex-clock", "yellow"),
        app("ingress", i18n.t("desktop.menu_ingress"), "ex-globe", "blue"),
        app("runtime", i18n.t("desktop.menu_runtime"), "terminal", "green"),
        app(
            "volumes",
            i18n.t("desktop.menu_volumes"),
            "ex-hard-drive",
            "blue"
        ),
        app("infra", i18n.t("desktop.menu_infra"), "ex-database", "yellow"),
        app(
            "dependencies",
            i18n.t("desktop.menu_dependencies"),
            "ex-network",
            "green"
        ),
    }
end

local function system_apps(): { App }
    return json.array {
        app("settings", i18n.t("desktop.menu_settings"), "settings", "gray"),
        app(
            "notifications",
            i18n.t("desktop.menu_notifications"),
            "ex-bell",
            "yellow"
        ),
        app("widgets", i18n.t("desktop.menu_widgets"), "ex-grid", "blue"),
        app("support", i18n.t("desktop.menu_support"), "ex-link", "gray"),
    }
end

--- Os aplicativos do menu, no idioma atual.
function M.publish_apps(): ()
    Stores.desktop.set {
        desktop_apps = apps(),
        desktop_system_apps = system_apps(),
    }
end

--- Abre um mini-app pelo nome da visão.
function M.open_app(view: string): ()
    for _, list in { apps(), system_apps() } do
        for _, entry in ipairs(list) do
            if entry.view == view then
                MiniApps.open { view = view, title = entry.label }
                return
            end
        end
    end
end

-- ── Busca ────────────────────────────────────────────────────────────────

local function publish(results: { Result }): ()
    Stores.desktop.set {
        desktop_search_results = json.array(results),
        desktop_search_is_empty = #results == 0,
    }
end

local function results_for(term: string): { Result }
    local results: { Result } = {}
    local function add(
        name: string,
        detail: string,
        icon: string,
        target: string
    ): ()
        if #results < LIMIT then
            table.insert(results, {
                position = #results + 1,
                name = name,
                detail = detail,
                icon = icon,
                first = #results == 0,
                target = target,
            })
        end
    end

    local folded = Search.fold(term)
    for _, list in { apps(), system_apps() } do
        for _, entry in ipairs(list) do
            if Search.rank(entry.label, folded) == 1 then
                add(
                    entry.label,
                    i18n.tr("aplicativo"),
                    entry.icon,
                    "app|" .. entry.view
                )
            end
        end
    end
    local stop_label = i18n.t("running.stop_all")
    if Search.rank(stop_label, folded) == 1 then
        add(stop_label, i18n.tr("ação"), icon_path("ex-square"), "stop_all")
    end
    local snap = State.snap
    local roots, index = Tree.build {
        projects = snap and snap.projects,
        services = snap and snap.services,
        jobs = snap and snap.jobs,
        infra = InfraStore.items(),
    }
    for _, node in ipairs(Search.find(roots, term)) do
        local parent = index[node.parent]
        local detail = node.type_label
        if node.kind ~= "project" and parent then
            detail ..= " · " .. parent.name
        end
        add(
            node.name,
            detail,
            Tree.icon(node),
            "node|" .. node.kind .. "|" .. node.ref
        )
    end
    return results
end

-- A Infra não vem no snapshot: é buscada uma vez, sem segurar o resto.
local function load_infra(): ()
    if not InfraStore.is_loaded() and State.api then
        Infra.load()
    end
end

--- O texto da busca mudou.
function M.type_search(text: string): ()
    Stores.desktop.set { desktop_search = text }
    local term = Helpers.trim(text)
    if term == "" then
        publish {}
        return
    end
    publish(results_for(term))
    load_infra()
    if Stores.desktop.desktop_search == text then
        publish(results_for(term))
    end
end

local function results(): { Result }
    local list = Stores.desktop.desktop_search_results
    return if type(list) == "table" then list else {}
end

--- Ctrl+K: abre o menu, com o campo de busca já em foco.
function M.open(): ()
    Stores.desktop.set { desktop_start_menu = "true" }
end

function M.close(): ()
    Stores.desktop.set { desktop_start_menu = "", desktop_search = "" }
    publish {}
end

--- Abre o resultado `position`.
function M.pick(position: number): ()
    local result = results()[position]
    if not result then
        return
    end
    M.close()
    local parts = string.split(result.target, "|")
    if parts[1] == "app" then
        M.open_app(parts[2])
    elseif parts[1] == "node" then
        MiniApps.open_explorer(parts[2] .. "|" .. parts[3] .. "|")
    else
        StopAll.run()
    end
end

--- Enter: abre o primeiro resultado.
function M.submit(): ()
    M.pick(1)
end

return M
