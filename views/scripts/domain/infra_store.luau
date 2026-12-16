--!strict
--!nolint FunctionUnused
-- domain/infra_store.luau — o Model da tela Infra (home/infra.component.gv):
-- bancos, brokers e armazenamentos que o servidor oferece aos projetos. Guarda
-- a lista achatada (grupo, item, recurso), publica o que a tela lê nos stores
-- e conversa com o daemon (`*_api`). Confirmações e toasts ficam nos
-- ViewModels (infra, access, infra_move_picker, infra_grant). Ver
-- docs/plano-infra-gerenciada.md.

local Api = require("../infra/net/api")
local State = require("../infra/state")
local Protocol = require("../types/protocol")
local SnapshotTypes = require("../types/snapshot")

local M = {}

type Item = Protocol.InfraItem

local items: { Item } = {}
local loaded = false

-- A lista achatada do último InfraList (quem a busca é
-- presentation/infra_view).
function M.set_items(list: { Item }): ()
    items = list
    loaded = true
end

--- Se já chegou alguma lista (antes disso, um item ausente não é um item
--- removido).
function M.is_loaded(): boolean
    return loaded
end

function M.items(): { Item }
    return items
end

local PRODUCTS: { [string]: boolean } = {
    postgres = true,
    postgresql = true,
    mysql = true,
    mariadb = true,
    mongodb = true,
    mongo = true,
    rabbitmq = true,
    redis = true,
    rustfs = true,
    minio = true,
}

function M.products(): { [string]: boolean }
    return PRODUCTS
end

local function projects(): { SnapshotTypes.SnapshotProject }
    local snap = State.snap
    return (snap and snap.projects) or {}
end

local function services(): { SnapshotTypes.SnapshotService }
    local snap = State.snap
    return (snap and snap.services) or {}
end

function M.project_name(project_id: string): string
    for _, project in ipairs(projects()) do
        if project.id == project_id then
            return project.name
        end
    end
    return project_id
end

function M.item_by_id(service_id: string): Item?
    for _, item in ipairs(items) do
        if item.service_id == service_id then
            return item
        end
    end
    return nil
end

-- Os serviços no ar que usam o item, em qualquer projeto.
function M.in_use(item: Item): boolean
    return next(item.running_by_project or {}) ~= nil
end

-- Se o serviço é da infra, pelo que já está na memória (sem esperar o daemon).
function M.is_infra(service_id: string): boolean
    for _, item in ipairs(items) do
        if item.service_id == service_id then
            return true
        end
    end
    local hosts: { [string]: boolean } = {}
    for _, project in ipairs(projects()) do
        if project.infra_host then
            hosts[project.id] = true
        end
    end
    for _, entry in ipairs(services()) do
        local record = entry.service
        if record and record.id == service_id then
            return hosts[record.spec.project_id] == true
        end
    end
    return false
end

-- Ações: devolvem o erro (nil = deu certo); quem chama avisa o usuário.
function M.plan(
    api: Api.Client,
    service_id: string
): (Protocol.InfraAdoptPlan?, string?)
    local response, problem =
        api:fetch { InfraAdoptPlan = { service_id = service_id } }
    return response and response.InfraAdoptPlan, problem
end

function M.adopt(api: Api.Client, service_id: string): string?
    local _, problem = api:fetch { InfraAdopt = { service_id = service_id } }
    return problem
end

function M.release(api: Api.Client, service_id: string): string?
    local _, problem = api:fetch { InfraRelease = { service_id = service_id } }
    return problem
end

-- `item` é o item da Infra aberto; `typed_name` só vale para bucket/banco (a
-- instância inteira não leva nome).
function M.grant(
    api: Api.Client,
    item: Item,
    project_id: string,
    typed_name: string
): string?
    if item.resource_kind == "Instance" then
        local _, problem = api:fetch {
            SharedAccessGrant = {
                server_service_id = item.service_id,
                project_id = project_id,
            },
        }
        return problem
    end
    local _, problem = api:fetch {
        ManagedDatabaseCreate = {
            server_service_id = item.service_id,
            project_id = project_id,
            name = typed_name,
            deliver = true,
        },
    }
    return problem
end

function M.remove(api: Api.Client, resource_id: string): string?
    local _, problem =
        api:fetch { ManagedDatabaseDelete = { id = resource_id } }
    return problem
end

function M.revoke(
    api: Api.Client,
    service_id: string,
    project_id: string
): string?
    local _, problem = api:fetch {
        SharedAccessRevoke = {
            server_service_id = service_id,
            project_id = project_id,
        },
    }
    return problem
end

-- O item que tem este recurso (banco/bucket), com o recurso.
function M.find_resource(resource_id: string): (Item?, Protocol.InfraResource?)
    for _, item in ipairs(items) do
        for _, resource in ipairs(item.resources) do
            if resource.id == resource_id then
                return item, resource
            end
        end
    end
    return nil, nil
end

return M
