--!strict
-- handlers/shell/explorer_actions.luau — o que cada entrada dos menus e cada
-- botão do Explorador faz. Uma ação recebe o item onde se clicou; sem
-- caminho, vale o escolhido na pasta, senão a própria pasta.

local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local Helpers = require("../../support/helpers")
local ProjectName = require("../../domain/project_name")
local Tree = require("../../presentation/explorer_tree")
local ExplorerApi = require("explorer_api")
local Edit = require("explorer_edit")
local Group = require("explorer_group")
local Grant = require("explorer_grant")
local Properties = require("explorer_properties")
local Remote = require("explorer_remote")
local Stream = require("stream")
local MiniApps = require("mini_apps")
local DesktopLayout = require("desktop_layout")
local Projects = require("../projects/projects")
local Environments = require("../projects/environments")
local Services = require("../services/services")
local Bundle = require("../services/bundle")
local Wizard = require("../services/wizard")
local ExecutionLogs = require("../services/detail/execution_logs")
local Jobs = require("../jobs/jobs")
local Infra = require("../../presentation/infra_view")

local M = {}

type Action = (node: Tree.Node) -> ()

local explorer = ExplorerApi.get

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
    Stream.refresh_now()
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
        Jobs.open_logs_window(node.last_run_id)
        return
    end
    ExecutionLogs.open_live {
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
        explorer_new_project_problem = "",
        explorer_new_environment_of = "",
    }
end

-- O projeto ou ambiente onde se clicou, senão o que está aberto.
local function project_folder(node: Tree.Node): Tree.Node?
    for _, folder in { node, explorer().current() or node } do
        if folder.kind == "project" or folder.kind == "environment" then
            return folder
        end
    end
    return nil
end

local function new_environment(node: Tree.Node): ()
    local folder = project_folder(node)
    if folder and folder.kind == "project" then
        Stores.explorer.set {
            explorer_new_project = true,
            explorer_new_project_name = "",
            explorer_new_project_problem = "",
            explorer_new_environment_of = folder.ref,
        }
    end
end

local function create_environment(project_id: string, name: string): ()
    local environment_id = Environments.create(project_id, name)
    if not environment_id then
        return
    end
    Stores.explorer.set { explorer_new_project = false }
    Stream.refresh_now()
    changed()
    local node = explorer().find("environment", environment_id)
    if node then
        explorer().navigate(node.parent, node.path)
    end
end

--- O nome digitado no diálogo: o aviso do nome reservado aparece na hora
--- (um ambiente vira "loja (nome)", que nunca é o reservado).
function M.type_project_name(text: string): ()
    local is_environment = (Stores.explorer.explorer_new_environment_of or "")
        ~= ""
    Stores.explorer.set {
        explorer_new_project_name = text,
        explorer_new_project_problem = if is_environment
            then ""
            else ProjectName.problem(text) or "",
    }
end

--- Cria o projeto (ou o ambiente) com o nome digitado (Enter ou o botão).
--- Vazio não faz nada.
function M.create_project(): ()
    local name = Helpers.trim(Stores.explorer.explorer_new_project_name)
    if name == "" then
        return
    end
    local origin_id = Stores.explorer.explorer_new_environment_of or ""
    if Stores.explorer.explorer_dialog_is_busy then
        return
    end
    if origin_id == "" and ProjectName.problem(name) then
        return
    end
    Stores.explorer.set { explorer_dialog_is_busy = true }
    if origin_id ~= "" then
        create_environment(origin_id, name)
    elseif Projects.create_project(name, "") then
        Stores.explorer.set { explorer_new_project = false }
        changed()
    end
    Stores.explorer.set { explorer_dialog_is_busy = false }
end

-- Vale para a pasta de projeto onde se clicou ou para a que está aberta.
local function new_service(node: Tree.Node): ()
    local folder = project_folder(node)
    if not folder then
        return
    end
    State.session.project_name = folder.name
    Wizard.open_wizard(folder.ref, "", false)
end

local function new_job(node: Tree.Node): ()
    local folder = project_folder(node)
    if folder then
        Jobs.open_new_job_for_project(folder.ref, folder.name)
    end
end

-- O ambiente comparado com a origem, numa janela própria.
local function compare(node: Tree.Node): ()
    if node.kind ~= "environment" then
        return
    end
    local origin = explorer().node(node.parent)
    MiniApps.open {
        view = "environment_compare",
        title = node.name .. " ↔ " .. (if origin then origin.name else ""),
        target = node.ref,
    }
end

local function carry(node: Tree.Node, direction: string): ()
    local environment = explorer().node(node.parent)
    if environment and environment.kind == "environment" then
        Environments.promote_service(environment.ref, node.ref, direction)
    end
end

-- A categoria da Infra limita o wizard ao que ela guarda.
local function new_infra(node: Tree.Node): ()
    local folder = if node.kind == "infra_category"
        then node
        else explorer().current()
    if folder and folder.kind == "infra_category" then
        State.session.project_name = "Infra"
        Wizard.open_wizard("", string.lower(folder.ref), true)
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
    Projects.delete_project(node.ref)
    changed()
end

local function properties(node: Tree.Node): ()
    if node.kind == "project" or node.kind == "environment" then
        Properties.open(node)
    elseif node.kind == "remote_project" or node.kind == "remote_service" then
        Remote.open_properties(node)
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
        MiniApps.open_explorer(node.kind .. "|" .. node.ref .. "|")
    end,
    pin_desktop = function(node)
        DesktopLayout.pin(node.kind, node.ref)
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
    new_job = new_job,
    new_environment = new_environment,
    compare = compare,
    open_origin = function(node)
        explorer().navigate(node.parent)
    end,
    destroy_environment = function(node)
        Environments.open_destroy(node.ref, node.name)
    end,
    promote = function(node)
        carry(node, "origin")
    end,
    bring = function(node)
        carry(node, "environment")
    end,
    deploy_all = function(node)
        Projects.deploy_all(node.ref)
    end,
    delete_project = delete_project,
    deploy = function(node)
        Services.start_deploy(node.ref)
    end,
    reload = reload_service,
    stop = function(node)
        Projects.service_stop_id(node.ref)
    end,
    logs = open_logs,
    export = function(node)
        Bundle.open_export_window(node.ref)
    end,
    delete_service = function(node)
        Projects.stop_delete_service(node.ref)
        if node.kind == "infra_item" then
            Infra.load()
        end
        changed()
    end,
    access = function(node)
        explorer().open_ref("infra_item", node.ref, "access")
    end,
    revoke_access = Grant.revoke,
    delete_resource = Grant.delete_resource,
    run_now = function(node)
        Jobs.run_now(node.ref)
    end,
    toggle_job = function(node)
        Jobs.toggle(node.ref)
    end,
    delete_job = function(node)
        Jobs.delete(node.ref)
        changed()
    end,
}

local FOLDER_ACTIONS: { [string]: () -> () } = {
    new_project = new_project,
    -- Arquivo → Importar…: o assistente, do começo.
    import_remote = function()
        Remote.open_import(nil)
    end,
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
    local chosen = explorer().chosen()
    -- Sem caminho, a ação é dos escolhidos. As de criar ("new_…") são da
    -- pasta aberta, seja o que for que esteja escolhido.
    local is_creation = string.sub(action, 1, 4) == "new_"
    if path == "" and #chosen > 1 and not is_creation then
        Group.run(action, chosen)
        return
    end
    local node = if path ~= ""
        then explorer().node(path)
        else explorer().target()
    if item_action and node then
        item_action(node)
    end
end

-- Para os testes: se o markup pede uma ação que existe.
function M.exists(action: string): boolean
    return ACTIONS[action] ~= nil or FOLDER_ACTIONS[action] ~= nil
end

return M
