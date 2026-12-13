--!strict
--!nolint FunctionUnused
-- domain/infra_store.luau — o Model da tela Infra (home/infra.component.gv):
-- bancos, brokers e armazenamentos que o servidor oferece aos projetos. Guarda
-- a lista achatada (grupo, item, recurso), publica o que a tela lê nos stores
-- e conversa com o daemon (`*_api`). Confirmações e toasts ficam nos
-- ViewModels (infra, access, infra_move_picker, infra_grant). Ver
-- docs/plano-infra-gerenciada.md.

local State = require("../infra/state")

local M = {}

local items: { any } = {}

-- A lista achatada do último InfraList (quem a busca é
-- presentation/infra_view).
function M.set_items(list: { any }): ()
    items = list
end

function M.items(): { any }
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

local function projects(): { any }
    local snap = State.snap
    return (snap and snap.projects) or {}
end

function M.project_name(project_id: string): string
    for _, project in ipairs(projects()) do
        if project.id == project_id then
            return project.name
        end
    end
    return project_id
end

function M.item_by_id(service_id: string): any
    for _, item in ipairs(items) do
        if item.service_id == service_id then
            return item
        end
    end
    return nil
end

-- Os serviços no ar que usam o item, em qualquer projeto.
function M.in_use(item: any): boolean
    return next(item.running_by_project or {}) ~= nil
end

-- Se o serviço é da infra, pelo que já está na memória (sem esperar o daemon).
function M.is_infra(service_id: string): boolean
    for _, item in ipairs(items) do
        local record = item.service
        if record and record.id == service_id then
            return true
        end
    end
    local snap = State.snap
    if not snap then
        return false
    end
    local hosts: { [string]: boolean } = {}
    for _, project in ipairs(snap.projects or {}) do
        if project.infra_host then
            hosts[project.id] = true
        end
    end
    for _, entry in ipairs(snap.services or {}) do
        local record = entry.service
        if record and record.id == service_id then
            return hosts[record.spec.project_id] == true
        end
    end
    return false
end

-- Ações: devolvem (ok, resposta); quem chama avisa o usuário.
function M.plan(api: any, service_id: string): (boolean, any)
    return api:rpc_checked { InfraAdoptPlan = { service_id = service_id } }
end

function M.adopt(api: any, service_id: string): (boolean, any)
    return api:rpc_checked { InfraAdopt = { service_id = service_id } }
end

function M.release(api: any, service_id: string): (boolean, any)
    return api:rpc_checked { InfraRelease = { service_id = service_id } }
end

-- `item` é o item da Infra aberto; `typed_name` só vale para bucket/banco (a
-- instância inteira não leva nome).
function M.grant(
    api: any,
    item: any,
    project_id: string,
    typed_name: string
): (boolean, any)
    local command: any = if item.resource_kind == "Instance"
        then {
            SharedAccessGrant = {
                server_service_id = item.service_id,
                project_id = project_id,
            },
        }
        else {
            ManagedDatabaseCreate = {
                server_service_id = item.service_id,
                project_id = project_id,
                name = typed_name,
                deliver = true,
            },
        }
    return api:rpc_checked(command)
end

function M.remove(api: any, resource_id: string): (boolean, any)
    return api:rpc_checked { ManagedDatabaseDelete = { id = resource_id } }
end

function M.revoke(
    api: any,
    service_id: string,
    project_id: string
): (boolean, any)
    return api:rpc_checked {
        SharedAccessRevoke = {
            server_service_id = service_id,
            project_id = project_id,
        },
    }
end

-- O item que tem este recurso (banco/bucket), com o recurso.
function M.find_resource(resource_id: string): (any?, any?)
    for _, item in ipairs(items) do
        for _, resource in ipairs(item.resources or {}) do
            if resource.id == resource_id then
                return item, resource
            end
        end
    end
    return nil, nil
end

return M
