--!strict
-- handlers/shell/explorer_grant.luau — o item da Infra solto num projeto: o
-- diálogo que cria o acesso (e o recurso), e o menu do atalho que aparece
-- depois: remover o acesso e excluir o recurso.

local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local Protocol = require("../../types/protocol")
local Helpers = require("../../support/helpers")
local Tree = require("../../presentation/explorer_tree")
local InfraStore = require("../../domain/infra_store")
local SharedAccess = require("../../domain/shared_access")
local ExplorerApi = require("explorer_api")
local Stream = require("stream")
local Infra = require("../../presentation/infra_view")

local M = {}

local explorer = ExplorerApi.get

--- O que se leva de um lugar ao outro: quem solta manda o caminho do item, e
--- daqui sai o resto.
export type Payload = {
    kind: string,
    ref: string,
    resource_kind: string,
    category: string,
    name: string,
}

--- A carga de um nó da árvore ou da pasta (nil = não é um item da Infra que se
--- possa dar a um projeto).
function M.payload(node: Tree.Node?): Payload?
    if not node or node.kind ~= "infra_item" then
        return nil
    end
    local item = InfraStore.item_by_id(node.ref)
    if not item then
        return nil
    end
    return {
        kind = node.kind :: string,
        ref = node.ref,
        resource_kind = item.resource_kind :: string,
        category = item.category :: string,
        name = item.name,
    }
end

-- Os nomes do que o projeto já tem no item, para o aviso do diálogo.
local function existing_text(
    item: Protocol.InfraItem,
    project_id: string
): string
    local names = {}
    for _, resource in ipairs(SharedAccess.resources_of(item, project_id)) do
        table.insert(names, resource.name)
    end
    if #names > 0 then
        return string.format(
            i18n.tr("Este projeto já tem aqui: %s."),
            table.concat(names, ", ")
        )
    end
    if SharedAccess.has_access(item, project_id) then
        return i18n.tr("Este projeto já tem acesso a esta instância.")
    end
    return ""
end

--- Solta o item `source_path` no projeto ou ambiente `target_path`: abre o
--- diálogo. Um destino que não serve não faz nada.
function M.drop(target_path: string, source_path: unknown): ()
    if type(source_path) ~= "string" then
        return
    end
    local target = explorer().node(target_path)
    local payload = M.payload(explorer().node(source_path))
    if
        not target
        or not payload
        or (target.kind ~= "project" and target.kind ~= "environment")
    then
        return
    end
    local item = InfraStore.item_by_id(payload.ref)
    if not item then
        return
    end
    local is_instance = item.resource_kind == "Instance"
    Stores.explorer_grant.set {
        grant_is_open = true,
        grant_session = Stores.explorer_grant.grant_session + 1,
        grant_item_id = item.service_id,
        grant_item_name = item.name,
        grant_project_id = target.ref,
        grant_project_path = target.path,
        grant_project_name = target.name,
        grant_resource_kind = item.resource_kind :: string,
        grant_suggested_name = if is_instance
            then ""
            else SharedAccess.suggested_name(
                item.resource_kind,
                target.name
            ),
        grant_existing = existing_text(item, target.ref),
        grant_can_create = not is_instance
            or not SharedAccess.has_access(item, target.ref),
        grant_problem = "",
        grant_is_busy = false,
    }
end

--- Fecha o diálogo, menos enquanto o daemon cria o recurso.
function M.close(): ()
    if not Stores.explorer_grant.grant_is_busy then
        Stores.explorer_grant.set { grant_is_open = false }
    end
end

-- O atalho do item dentro do projeto.
local function link_path(project_path: string, item_id: string): string?
    local folder = explorer().node(project_path)
    for _, child in ipairs(if folder then folder.children else {}) do
        if child.kind == "infra_link" and child.ref == item_id then
            return child.path
        end
    end
    return nil
end

local function reload(): ()
    Infra.load()
    Stream.refresh_now()
    explorer().publish()
    broadcast("server_changed")
end

--- "Abrir" no aviso de que o projeto já tem acesso: vai ao atalho dele.
function M.open_existing(): ()
    local store = Stores.explorer_grant
    local path = link_path(store.grant_project_path, store.grant_item_id)
    M.close()
    if path then
        explorer().navigate(store.grant_project_path, path)
    end
end

--- Envia o formulário. O nome em branco vale o sugerido.
function M.submit(typed: SharedAccess.Form): ()
    local store = Stores.explorer_grant
    local api = State.api
    local item = InfraStore.item_by_id(store.grant_item_id)
    if store.grant_is_busy or not api or not item then
        return
    end
    local form: SharedAccess.Form = {
        name = if Helpers.trim(typed.name) == ""
            then store.grant_suggested_name
            else Helpers.trim(typed.name),
        options = typed.options,
    }
    local project_id = store.grant_project_id
    local problem = SharedAccess.problem(item, project_id, form)
    if problem then
        store.set { grant_problem = problem }
        return
    end
    store.set { grant_is_busy = true, grant_problem = "" }
    problem = SharedAccess.grant(api, item, project_id, form)
    store.set { grant_is_busy = false }
    if problem then
        store.set { grant_problem = problem }
        return
    end
    store.set { grant_is_open = false }
    toast {
        message = string.format(
            i18n.tr("%s liberado para %s; vale no próximo deploy do projeto"),
            item.name,
            store.grant_project_name
        ),
        kind = "success",
    }
    reload()
    local path = link_path(store.grant_project_path, item.service_id)
    if path then
        explorer().navigate(store.grant_project_path, path)
    end
end

-- ── O menu do atalho ─────────────────────────────────────────────────────

-- Os serviços do projeto que estão no ar usando o item.
local function in_use_text(service_id: string, project_id: string): string
    local item = InfraStore.item_by_id(service_id)
    local running = item and item.running_by_project
    local names = running and running[project_id] or {}
    if #names == 0 then
        return ""
    end
    return " "
        .. string.format(
            i18n.tr("Em uso agora por: %s."),
            table.concat(names, ", ")
        )
end

local function finish(problem: string?, message: string): ()
    if problem then
        toast { message = problem, kind = "error" }
        return
    end
    toast { message = message, kind = "success" }
    reload()
end

local function project_of(link: Tree.Node): Tree.Node?
    return explorer().node(link.parent)
end

--- "Remover acesso" do atalho: o projeto deixa de alcançar a instância.
function M.revoke(link: Tree.Node): ()
    local project = project_of(link)
    local api = State.api
    if not api or not project then
        return
    end
    local confirmed = confirm {
        title = string.format(
            i18n.tr("Remover o acesso de %s a %s?"),
            project.name,
            link.name
        ),
        message = i18n.tr(
            "Os serviços do projeto deixam de alcançar este item."
        ) .. in_use_text(link.ref, project.ref),
        confirm_label = i18n.tr("Remover acesso"),
        destructive = true,
    }
    if confirmed then
        finish(
            InfraStore.revoke(api, link.ref, project.ref),
            i18n.tr("acesso revogado")
        )
    end
end

--- "Excluir recurso" do atalho: o database, vhost ou bucket do projeto. Com
--- mais de um, a escolha é na aba Acessos.
function M.delete_resource(link: Tree.Node): ()
    local project = project_of(link)
    local api = State.api
    local resource = link.resources[1]
    if not api or not project or not resource then
        return
    end
    if #link.resources > 1 then
        toast {
            message = i18n.tr(
                "Este projeto tem mais de um recurso aqui: escolha qual na "
                    .. "aba Acessos."
            ),
            kind = "info",
        }
        explorer().open_ref("infra_item", link.ref, "access")
        return
    end
    local item = InfraStore.item_by_id(link.ref)
    local message = if item and item.resource_kind == "Bucket"
        then i18n.tr(
            "O projeto deixa de receber a variável. O bucket e os "
                .. "arquivos continuam no armazenamento."
        )
        else i18n.tr("Os dados dele são apagados, sem volta.")
    local confirmed = confirm {
        title = string.format(
            i18n.tr("Excluir %s, de %s?"),
            resource.name,
            project.name
        ),
        message = message .. in_use_text(link.ref, project.ref),
        confirm_label = i18n.tr("Excluir recurso"),
        destructive = true,
    }
    if confirmed then
        finish(
            InfraStore.remove(api, resource.id),
            string.format(i18n.tr("%s removido"), resource.name)
        )
    end
end

return M
