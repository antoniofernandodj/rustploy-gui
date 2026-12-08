--!strict
--!nolint FunctionUnused
-- handlers/infra.luau — tela Infra (home/infra.component.gv): bancos, brokers e
-- armazenamentos que o servidor oferece aos projetos. A lista é achatada (grupo,
-- item, recurso) para a tela. Ver docs/plano-infra-gerenciada.md.

local State = require("../state")
local format = require("../format")

local M = {}

local items: { any } = {}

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

local function projects(): { any }
    local snap = State.snap
    return (snap and snap.projects) or {}
end

local function project_name(project_id: string): string
    for _, project in ipairs(projects()) do
        if project.id == project_id then
            return project.name
        end
    end
    return project_id
end

local function item_by_id(service_id: string): any
    for _, item in ipairs(items) do
        if item.service_id == service_id then
            return item
        end
    end
    return nil
end

-- Os serviços no ar que usam o item, em qualquer projeto.
local function in_use(item: any): boolean
    return next(item.running_by_project or {}) ~= nil
end

-- Uma grade de cards por categoria, com o MESMO card de serviço do projeto.
local function cards(category: string): string
    local pairs_of_category = {}
    for _, last_pair in ipairs(State.last_pairs) do
        local item = item_by_id(last_pair.svc.id)
        if item and item.category == category then
            table.insert(pairs_of_category, last_pair)
        end
    end
    local rows = json.decode(
        format.service_rows(
            pairs_of_category,
            State.metrics_by_id,
            State.search_term
        )
    )
    for _, grid_row in ipairs(rows) do
        for _, card in ipairs(grid_row.cards) do
            local item = item_by_id(card.id)
            card.can_delete = item == nil or not in_use(item)
        end
    end
    return json.encode(json.array(rows))
end

-- Aba "Acessos" do item aberto na tela de serviço.
local function publish_access(): ()
    local item = item_by_id(tostring(ctx.selected_service or ""))
    ctx.service_is_infra = item ~= nil
    if not item then
        ctx.infra_access_rows = json.array {}
        return
    end
    local running = item.running_by_project or {}
    local function entry(fields: { [string]: any }, project_id: string): any
        local names = running[project_id] or {}
        fields.locked = #names > 0
        fields.locked_by = if #names > 0
            then string.format(
                i18n.tr("em uso por: %s"),
                table.concat(names, ", ")
            )
            else ""
        return fields
    end
    local rows = {}
    local listed: { [string]: boolean } = {}
    for _, resource in ipairs(item.resources or {}) do
        listed[resource.project_id] = true
        table.insert(
            rows,
            entry({
                title = resource.name,
                detail = project_name(resource.project_id)
                    .. " · "
                    .. resource.env_var,
                resource_id = resource.id,
                access = "",
            }, resource.project_id)
        )
    end
    for _, project_id in ipairs(item.project_ids or {}) do
        if not listed[project_id] then
            table.insert(
                rows,
                entry({
                    title = project_name(project_id),
                    detail = "",
                    resource_id = "",
                    access = item.service_id .. "|" .. project_id,
                }, project_id)
            )
        end
    end
    ctx.infra_access_rows = json.array(rows)
    ctx.infra_access_needs_name = item.resource_kind ~= "Instance"
    ctx.infra_access_is_bucket = item.resource_kind == "Bucket"
end

function M.publish(): ()
    local count: { [string]: number } = {}
    for _, item in ipairs(items) do
        count[item.category] = (count[item.category] or 0) + 1
    end
    ctx.infra_has_database = count.Database ~= nil
    ctx.infra_has_broker = count.Broker ~= nil
    ctx.infra_has_storage = count.Storage ~= nil
    ctx.infra_empty = #items == 0
    ctx.infra_database_rows = cards("Database")
    ctx.infra_broker_rows = cards("Broker")
    ctx.infra_storage_rows = cards("Storage")
    publish_access()

    local project_options = {}
    for _, project in ipairs(projects()) do
        if not project.infra_host then
            table.insert(
                project_options,
                { id = project.id, label = project.name }
            )
        end
    end
    ctx.infra_project_options = json.array(project_options)

    local candidates = {}
    local snap = State.snap
    for _, pair in ipairs((snap and snap.services) or {}) do
        local spec = pair.service.spec
        if
            spec.source.Compose
            and spec.shared
            and not spec.shared.infra
            and PRODUCTS[string.lower(spec.product or "")]
        then
            table.insert(candidates, {
                id = pair.service.id,
                label = spec.name .. " (" .. (pair.project_name or "") .. ")",
            })
        end
    end
    ctx.infra_candidate_options = json.array(candidates)
    ctx.infra_has_candidates = #candidates > 0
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

function M.load(): ()
    local api = State.api
    if not api then
        return
    end
    local list_ok, list_response = api:rpc("InfraList")
    items = (list_ok and list_response.Infra) or {}
    ctx.infra_move_choice = ""
    ctx.infra_plan_open = ctx.infra_plan_open or false
    M.publish()
end

local function trimmed(value: any): string
    return (tostring(value or "")):match("^%s*(.-)%s*$") or ""
end

local function fail(response: any): ()
    toast { message = tostring(response), kind = "error" }
end

local function succeed(message: string): ()
    toast { message = message, kind = "success" }
end

function infra_refresh(): ()
    M.load()
end

function infra_pick(key: string, value: any): ()
    ctx[key] = value
end

function infra_plan(service_id: any): ()
    ctx.infra_move_choice = service_id
    local api = State.api
    if not api or tostring(service_id or "") == "" then
        return
    end
    local plan_ok, response =
        api:rpc_checked { InfraAdoptPlan = { service_id = service_id } }
    if not plan_ok or not response.InfraAdoptPlan then
        fail(response)
        return
    end
    local plan = response.InfraAdoptPlan
    ctx.infra_plan_service = service_id
    ctx.infra_plan_changes = table.concat(plan.changes, "\n")
    ctx.infra_plan_unchanged = table.concat(plan.unchanged, "\n")
    ctx.infra_plan_blockers = table.concat(plan.blockers, "\n")
    ctx.infra_plan_open = true
end

function infra_plan_cancel(): ()
    ctx.infra_plan_open = false
end

function infra_adopt(): ()
    local api = State.api
    if not api then
        return
    end
    local adopt_ok, response = api:rpc_checked {
        InfraAdopt = { service_id = ctx.infra_plan_service },
    }
    if not adopt_ok then
        fail(response)
        return
    end
    ctx.infra_plan_open = false
    succeed(i18n.tr("item movido para a Infra"))
    M.load()
end

function infra_release(service_id: string): ()
    local api = State.api
    local item = item_by_id(service_id)
    if not api or not item then
        return
    end
    local confirmed = confirm {
        title = string.format(i18n.tr("Tirar %s da Infra?"), item.name),
        message = i18n.tr(
            "Ele volta a ser um serviço do projeto. Dados e acessos não mudam."
        ),
        confirm_label = i18n.tr("Tirar da Infra"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    local release_ok, response =
        api:rpc_checked { InfraRelease = { service_id = service_id } }
    if release_ok then
        succeed(i18n.tr("item devolvido ao projeto"))
        M.load()
    else
        fail(response)
    end
end

function infra_grant(): ()
    local api = State.api
    local item = item_by_id(tostring(ctx.selected_service or ""))
    local project_id = tostring(ctx.infra_grant_project or "")
    local name = trimmed(ctx.infra_grant_name)
    local whole = item ~= nil and item.resource_kind == "Instance"
    if
        not api
        or not item
        or project_id == ""
        or (not whole and name == "")
    then
        fail(i18n.tr("Escolha o projeto e o nome."))
        return
    end
    local command: any = if whole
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
                name = name,
                deliver = true,
            },
        }
    local grant_ok, response = api:rpc_checked(command)
    if grant_ok then
        ctx.infra_grant_name = ""
        succeed(i18n.tr("acesso criado; vale no próximo deploy do projeto"))
        M.load()
    else
        fail(response)
    end
end

function infra_remove(resource_id: string): ()
    local api = State.api
    if not api then
        return
    end
    for _, item in ipairs(items) do
        for _, resource in ipairs(item.resources or {}) do
            if resource.id == resource_id then
                local message = if item.resource_kind == "Bucket"
                    then i18n.tr(
                        "O projeto deixa de receber a variável. O bucket e os arquivos continuam no armazenamento."
                    )
                    else i18n.tr("Os dados dele são apagados, sem volta.")
                local confirmed = confirm {
                    title = string.format(i18n.tr("Apagar %s?"), resource.name),
                    message = message,
                    confirm_label = i18n.tr("Apagar"),
                    destructive = true,
                }
                if not confirmed then
                    return
                end
                local remove_ok, response = api:rpc_checked {
                    ManagedDatabaseDelete = { id = resource_id },
                }
                if remove_ok then
                    succeed(
                        string.format(i18n.tr("%s removido"), resource.name)
                    )
                    M.load()
                else
                    fail(response)
                end
                return
            end
        end
    end
end

function infra_revoke(access: string): ()
    local api = State.api
    local service_id, project_id = access:match("^([^|]+)|(.+)$")
    if not api or not service_id or not project_id then
        return
    end
    local confirmed = confirm {
        title = string.format(
            i18n.tr("Revogar o acesso de %s?"),
            project_name(project_id)
        ),
        message = i18n.tr(
            "Os serviços do projeto deixam de alcançar este item."
        ),
        confirm_label = i18n.tr("Revogar"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    local revoke_ok, response = api:rpc_checked {
        SharedAccessRevoke = {
            server_service_id = service_id,
            project_id = project_id,
        },
    }
    if revoke_ok then
        succeed(i18n.tr("acesso revogado"))
        M.load()
    else
        fail(response)
    end
end

return M
