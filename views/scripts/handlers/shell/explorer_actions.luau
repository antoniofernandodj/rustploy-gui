--!strict
-- handlers/shell/explorer_actions.luau — o que cada entrada dos menus e cada
-- botão do Explorador faz. Uma ação recebe o item onde se clicou; sem
-- caminho, vale o escolhido na pasta, senão a própria pasta.

local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local Helpers = require("../../support/helpers")
local Tree = require("../../presentation/explorer_tree")
local Edit = require("explorer_edit")

local M = {}

type Action = (node: Tree.Node) -> ()

local function explorer()
    return require("explorer")
end

local function projects()
    return require("../projects/projects")
end

local function services()
    return require("../services/services")
end

local function jobs()
    return require("../jobs/jobs")
end

local function wizard()
    return require("../services/wizard")
end

local function changed(): ()
    explorer().publish()
    broadcast("server_changed")
end

local function reload_service(node: Tree.Node): ()
    local api = State.api
    if not api then
        return
    end
    local ok, response =
        api:rpc_checked { ServiceReload = { service_id = node.ref } }
    if ok then
        toast { message = i18n.tr("recarregando…"), kind = "info" }
    else
        toast { message = tostring(response), kind = "error" }
    end
    require("stream").refresh_now()
end

local function open_logs(node: Tree.Node): ()
    if node.kind == "job" then
        if node.last_run_id == "" then
            toast {
                message = i18n.tr("Este job ainda não rodou."),
                kind = "info",
            }
            return
        end
        jobs().open_logs_window(node.last_run_id)
        return
    end
    require("../services/detail/execution_logs").open_live {
        service_id = node.ref,
        service_name = node.name,
        api_url = tostring(Stores.api.api_url or ""),
        api_token = tostring(Stores.credential.api_token or ""),
    }
end

local function new_project(): ()
    Stores.explorer.set {
        explorer_new_project = true,
        explorer_new_project_name = "",
    }
end

--- Cria o projeto com o nome digitado (Enter ou o botão). Vazio não faz nada.
function M.create_project(): ()
    local name = Helpers.trim(Stores.explorer.explorer_new_project_name)
    if name == "" then
        return
    end
    if projects().create_project(name, "") then
        Stores.explorer.set { explorer_new_project = false }
        changed()
    end
end

-- Vale para a pasta de projeto onde se clicou ou para a que está aberta.
local function new_service(node: Tree.Node): ()
    local folder = if node.kind == "project" or node.kind == "environment"
        then node
        else explorer().current()
    if
        not folder
        or (folder.kind ~= "project" and folder.kind ~= "environment")
    then
        return
    end
    State.session.project_name = folder.name
    wizard().open_wizard(folder.ref, "", false)
end

-- A categoria da Infra limita o wizard ao que ela guarda.
local function new_infra(node: Tree.Node): ()
    local folder = if node.kind == "infra_category"
        then node
        else explorer().current()
    if folder and folder.kind == "infra_category" then
        State.session.project_name = "Infra"
        wizard().open_wizard("", string.lower(folder.ref), true)
    end
end

local function delete_project(node: Tree.Node): ()
    if Tree.has_content(node) then
        toast {
            message = i18n.tr(
                "Remova os serviços e os jobs antes de excluir o projeto."
            ),
            kind = "warning",
        }
        return
    end
    projects().delete_project(node.ref)
    changed()
end

local function properties(node: Tree.Node): ()
    if node.kind == "project" or node.kind == "environment" then
        require("explorer_properties").open(node)
    else
        explorer().navigate(node.path)
    end
end

local ACTIONS: { [string]: Action } = {
    open = function(node)
        explorer().enter_row(node.path)
    end,
    open_tab = function(node)
        explorer().new_tab(node.path)
    end,
    open_window = function(node)
        require("mini_apps").open_explorer(node.kind .. "|" .. node.ref .. "|")
    end,
    pin_desktop = function(node)
        require("desktop_layout").pin(node.kind, node.ref)
        toast {
            message = i18n.tr("Atalho fixado na área de trabalho."),
            kind = "success",
        }
    end,
    rename = function(node)
        -- O nome é editado na pasta: da árvore, vai até ela.
        if explorer().target() ~= node or explorer().current() == node then
            explorer().navigate(node.parent, node.path)
        end
        Edit.start_rename(node.path)
    end,
    copy = function(node)
        Edit.copy(node.path)
    end,
    cut = function(node)
        Edit.cut(node.path)
    end,
    paste = function(node)
        Edit.paste(node.path)
    end,
    properties = properties,
    move_up = function(node)
        explorer().move_row(node.path, -1)
    end,
    move_down = function(node)
        explorer().move_row(node.path, 1)
    end,
    new_service = new_service,
    new_infra = new_infra,
    deploy_all = function(node)
        projects().deploy_all(node.ref)
    end,
    delete_project = delete_project,
    deploy = function(node)
        services().start_deploy(node.ref)
    end,
    reload = reload_service,
    stop = function(node)
        projects().service_stop_id(node.ref)
    end,
    logs = open_logs,
    export = function(node)
        require("../services/bundle").open_export_window(node.ref)
    end,
    delete_service = function(node)
        projects().stop_delete_service(node.ref)
        if node.kind == "infra_item" then
            require("../../presentation/infra_view").load()
        end
        changed()
    end,
    access = function(node)
        explorer().open_ref("infra_item", node.ref, "access")
    end,
    run_now = function(node)
        jobs().run_now(node.ref)
    end,
    toggle_job = function(node)
        jobs().toggle(node.ref)
    end,
    delete_job = function(node)
        jobs().delete(node.ref)
        changed()
    end,
}

local FOLDER_ACTIONS: { [string]: () -> () } = {
    new_project = new_project,
    sort_name = function()
        explorer().set_sort("name")
    end,
    sort_modified = function()
        explorer().set_sort("modified")
    end,
    sort_free = function()
        explorer().set_sort("free")
    end,
    refresh = function()
        explorer().refresh()
    end,
    paste_here = function()
        Edit.paste()
    end,
    select_all = function()
        explorer().select_all()
    end,
    invert_selection = function()
        explorer().invert_selection()
    end,
    undo = Edit.undo,
    redo = Edit.redo,
    copy_chosen = function()
        Edit.copy()
    end,
    cut_chosen = function()
        Edit.cut()
    end,
}

--- Roda a ação do menu. Um item que sumiu nesse meio-tempo não faz nada.
function M.run(action: string, path: string): ()
    local folder_action = FOLDER_ACTIONS[action]
    if folder_action then
        folder_action()
        return
    end
    local item_action = ACTIONS[action]
    local node = if path ~= "" then explorer().node(path) else explorer().target()
    if item_action and node then
        item_action(node)
    end
end

-- Para os testes: se o markup pede uma ação que existe.
function M.exists(action: string): boolean
    return ACTIONS[action] ~= nil or FOLDER_ACTIONS[action] ~= nil
end

return M
