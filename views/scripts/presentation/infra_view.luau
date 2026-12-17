--!strict
--!nolint FunctionUnused
-- presentation/infra_view.luau — o que a tela Infra lê dos stores, derivado do
-- Model (domain/infra_store): cartões por categoria, linhas de acesso do item
-- aberto, opções de projeto e candidatos. `load` busca o InfraList e
-- republica; o snapshot chama `publish` a cada atualização e a tela de serviço
-- chama `load` ao abrir um item.

local SnapshotTypes = require("../types/snapshot")
local Stores = require("../infra/screen_stores")
local State = require("../infra/state")
local format = require("./format")
local store = require("../domain/infra_store")

local M = {}
local move_session = 0

local function projects(): { any }
    local snap = State.snap
    return (snap and snap.projects) or {}
end

-- Uma grade de cards por categoria, com o MESMO card de serviço do projeto.
local function cards(category: string): string
    local pairs_of_category = {}
    for _, last_pair in ipairs(State.last_pairs) do
        local item = store.item_by_id(last_pair.svc.id)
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
            local item = store.item_by_id(card.id)
            card.can_delete = item == nil or not store.in_use(item)
        end
    end
    return json.encode(json.array(rows))
end

-- Aba "Acessos" do item aberto na tela de serviço.
local function publish_access(): ()
    local item = store.item_by_id(
        tostring(Stores.selection_service.selected_service or "")
    )
    Stores.service_shared.set { service_is_infra = item ~= nil }
    if not item then
        Stores.access.set { infra_access_rows = json.array {} }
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
                detail = store.project_name(resource.project_id)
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
                    title = store.project_name(project_id),
                    detail = "",
                    resource_id = "",
                    access = item.service_id .. "|" .. project_id,
                }, project_id)
            )
        end
    end
    Stores.access.set { infra_access_rows = json.array(rows) }
    Stores.infra_grant.set {
        infra_access_needs_name = item.resource_kind ~= "Instance",
    }
    Stores.access.set {
        infra_access_is_bucket = item.resource_kind == "Bucket",
    }
end

function M.publish(): ()
    local count: { [string]: number } = {}
    for _, item in ipairs(store.items()) do
        count[item.category] = (count[item.category] or 0) + 1
    end
    Stores.infra.set {
        infra_has_database = count.Database ~= nil,
        infra_has_broker = count.Broker ~= nil,
        infra_has_storage = count.Storage ~= nil,
    }
    Stores.infra.set { infra_empty = #store.items() == 0 }
    Stores.infra.set("infra_database_rows", cards("Database"))
    Stores.infra.set("infra_broker_rows", cards("Broker"))
    Stores.infra.set("infra_storage_rows", cards("Storage"))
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
    Stores.infra_grant.set {
        infra_project_options = json.array(project_options),
    }

    local candidates = {}
    local snap = State.snap
    local services: { SnapshotTypes.SnapshotService } = (
        snap and snap.services
    ) or {}
    for _, pair in ipairs(services) do
        local spec = pair.service.spec
        if
            spec.source.Compose
            and spec.shared
            and not spec.shared.infra
            and store.products()[string.lower(spec.product or "")]
        then
            table.insert(candidates, {
                id = pair.service.id,
                label = spec.name .. " (" .. (pair.project_name or "") .. ")",
            })
        end
    end
    Stores.infra_move_picker.set {
        infra_candidate_options = json.array(candidates),
    }
    Stores.infra.set { infra_has_candidates = #candidates > 0 }
end

function M.load(): ()
    local api = State.api
    if not api then
        return
    end
    local list_ok, list_response = api:rpc("InfraList")
    store.set_items((list_ok and list_response.Infra) or {})
    move_session += 1
    Stores.infra.set("infra_move_session", move_session)
    Stores.infra.set {
        infra_plan_open = Stores.infra.infra_plan_open or false,
    }
    M.publish()
end

return M
