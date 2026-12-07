--!strict
--!nolint FunctionUnused
-- handlers/infra.luau — tela Infra (home/infra.component.gv): bancos, brokers e
-- armazenamentos que o servidor oferece aos projetos. A lista é achatada (grupo,
-- item, recurso) para a tela. Ver docs/plano-infra-gerenciada.md.

local State = require("../state")

local M = {}

local items: { any } = {}
local catalog: { [string]: { any } } = {}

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

local function row(kind: string, fields: { [string]: any }): { [string]: any }
    local base: { [string]: any } = {
        kind = kind,
        title = "",
        detail = "",
        service_id = "",
        resource_id = "",
        project_id = "",
    }
    for key, value in pairs(fields) do
        base[key] = value
    end
    return base
end

function M.publish(): ()
    local rows = {}
    local groups = {
        { category = "Database", label = i18n.tr("Bancos") },
        { category = "Broker", label = i18n.tr("Brokers e cache") },
        { category = "Storage", label = i18n.tr("Armazenamento") },
    }
    for _, group in ipairs(groups) do
        table.insert(rows, row("group", { title = group.label }))
        for _, item in ipairs(items) do
            if item.category == group.category then
                table.insert(
                    rows,
                    row("item", {
                        title = item.name,
                        detail = item.product .. " · " .. item.status,
                        service_id = item.service_id,
                    })
                )
                local listed: { [string]: boolean } = {}
                for _, resource in ipairs(item.resources or {}) do
                    listed[resource.project_id] = true
                    table.insert(
                        rows,
                        row("resource", {
                            title = resource.name,
                            detail = project_name(resource.project_id)
                                .. " · "
                                .. resource.env_var,
                            service_id = item.service_id,
                            resource_id = resource.id,
                        })
                    )
                end
                for _, project_id in ipairs(item.project_ids or {}) do
                    if not listed[project_id] then
                        table.insert(
                            rows,
                            row("access", {
                                title = project_name(project_id),
                                service_id = item.service_id,
                                project_id = item.service_id
                                    .. "|"
                                    .. project_id,
                            })
                        )
                    end
                end
            end
        end
    end
    ctx.infra_rows = json.array(rows)

    local item_options = {}
    for _, item in ipairs(items) do
        table.insert(item_options, { id = item.service_id, label = item.name })
    end
    ctx.infra_item_options = json.array(item_options)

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

function M.load(): ()
    local api = State.api
    if not api then
        return
    end
    local list_ok, list_response = api:rpc("InfraList")
    items = (list_ok and list_response.Infra) or {}
    ctx.infra_move_choice = ""
    ctx.infra_new_open = ctx.infra_new_open or false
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

local function publish_engines(): ()
    local key = ctx.infra_new_category or "database"
    local options = {}
    for _, engine in ipairs(catalog[key] or {}) do
        table.insert(options, { id = engine.id, label = engine.label })
    end
    ctx.infra_engine_options = json.array(options)
end

function infra_new(): ()
    local api = State.api
    if not api then
        return
    end
    local catalog_ok, response = api:rpc { WizardCatalog = { search = "" } }
    if not catalog_ok or not response.WizardCatalog then
        fail(response)
        return
    end
    local raw = response.WizardCatalog
    catalog = {
        database = json.decode(raw.dbs),
        broker = json.decode(raw.brokers),
        storage = json.decode(raw.storages or "[]"),
    }
    ctx.infra_category_options = json.array {
        { id = "database", label = i18n.tr("Banco") },
        { id = "broker", label = i18n.tr("Broker ou cache") },
        { id = "storage", label = i18n.tr("Armazenamento") },
    }
    ctx.infra_new_category = "database"
    ctx.infra_new_engine = ""
    ctx.infra_new_name = ""
    publish_engines()
    ctx.infra_new_open = true
end

function infra_category(value: any): ()
    ctx.infra_new_category = value
    ctx.infra_new_engine = ""
    publish_engines()
end

function infra_new_cancel(): ()
    ctx.infra_new_open = false
end

function infra_create(): ()
    local api = State.api
    local engine = ctx.infra_new_engine or ""
    local name = trimmed(ctx.infra_new_name)
    if not api or engine == "" or name == "" then
        fail(i18n.tr("Escolha o motor e o nome."))
        return
    end
    local create_ok, response = api:rpc_checked {
        InfraCreate = {
            kind = ctx.infra_new_category,
            id = engine,
            project_id = "",
            name = name,
        },
    }
    if not create_ok or not response.Service then
        fail(response)
        return
    end
    ctx.infra_new_open = false
    local deploy_ok, deploy_response = api:rpc_checked {
        DeployStart = { service_id = response.Service.id },
    }
    if deploy_ok then
        succeed(i18n.tr("item criado; fazendo o deploy"))
    else
        fail(deploy_response)
    end
    M.load()
end

function infra_plan(service_id: any): ()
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
    local item = item_by_id(tostring(ctx.infra_grant_item or ""))
    local project_id = tostring(ctx.infra_grant_project or "")
    local name = trimmed(ctx.infra_grant_name)
    local whole = item ~= nil and item.resource_kind == "Instance"
    if
        not api
        or not item
        or project_id == ""
        or (not whole and name == "")
    then
        fail(i18n.tr("Escolha o item, o projeto e o nome."))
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
