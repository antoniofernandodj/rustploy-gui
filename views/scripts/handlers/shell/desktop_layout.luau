--!strict
-- Atalhos e ordenação da área de trabalho são preferências do cliente.
local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local Helpers = require("../../support/helpers")
local InfraStore = require("../../domain/infra_store")
local Tree = require("../../presentation/explorer_tree")
local Time = require("../../presentation/time")

local M = {}

export type Pin = { kind: string, ref: string }
type Positions = { [string]: number }
type Layout = { pins: { Pin }, sort_mode: string, positions: Positions }
--- O que uma janela manda às outras quando as preferências mudam.
export type Payload = { server: string, layout: unknown, widgets: unknown }

-- Um lugar da grade; sem item, os campos ficam vazios.
type Slot = {
    slot_id: string,
    has_item: boolean,
    id: string,
    kind: string,
    ref: string,
    name: string,
    icon: string,
    tone: string,
}

-- A chave de um atalho no mapa de posições.
local function pin_key(pin: Pin): string
    return string.format("%s#%d:%s", pin.kind, #pin.ref, pin.ref)
end

local function storage_key(): string
    local address = tostring(Stores.api.api_url or "servidor")
    return "desktop_layout:" .. string.gsub(address, "[^%w%-_.]", "_")
end

local function widgets_key(): string
    return storage_key() .. ":widgets"
end

-- O `storage` é um arquivo por janela: quem muda o layout manda tudo o que é
-- preferência (atalhos e widgets), e as outras janelas gravam a sua cópia.
function M.payload(): Payload
    return {
        server = tostring(Stores.api.api_url or ""),
        layout = storage.get(storage_key()),
        widgets = storage.get(widgets_key()),
    }
end

local function broadcast_layout_change(): ()
    broadcast("desktop_layout_changed", M.payload())
end

function M.receive(payload: unknown): ()
    local sent = Helpers.fields(payload)
    if sent.server ~= tostring(Stores.api.api_url or "") then
        return
    end
    if type(sent.layout) == "table" then
        storage.set(storage_key(), sent.layout)
    end
    if type(sent.widgets) == "table" then
        storage.set(widgets_key(), sent.widgets)
    end
    M.refresh()
end

-- As preferências de widgets, para semear uma janela recém-aberta.
function M.widgets(): { [string]: boolean }
    local saved = storage.get(widgets_key())
    return {
        server = type(saved) ~= "table" or saved.server ~= false,
        deploys = type(saved) ~= "table" or saved.deploys ~= false,
    }
end

-- O layout salvo, com o padrão no que faltar.
local function layout(): Layout
    local saved = storage.get(storage_key())
    if type(saved) ~= "table" then
        return { pins = {}, sort_mode = "free", positions = {} }
    end
    local mode = saved.sort_mode
    return {
        pins = if type(saved.pins) == "table" then saved.pins else {},
        sort_mode = if mode == "name" or mode == "modified"
            then mode
            else "free",
        positions = if type(saved.positions) == "table"
            then saved.positions
            else {},
    }
end

local function write(
    pins: { Pin },
    sort_mode: string?,
    positions: Positions?
): ()
    local saved = layout()
    storage.set(storage_key(), {
        pins = pins,
        sort_mode = sort_mode or saved.sort_mode,
        positions = positions or saved.positions,
    })
end

local function icon(kind: string): string
    if kind == "project" or kind == "environment" then
        return "assets/icons/ex-folder.svg"
    elseif kind == "job" then
        return "assets/icons/ex-clock.svg"
    elseif kind == "infra_item" or kind == "infra_link" then
        return "assets/icons/ex-database.svg"
    end
    return "assets/icons/ex-box.svg"
end

function M.refresh(): ()
    local saved = layout()
    local pins, mode = saved.pins, saved.sort_mode
    local widgets = M.widgets()
    local show_server = widgets.server
    local show_deploys = widgets.deploys
    local snap = State.snap
    if not snap then
        Stores.desktop.set {
            desktop_shortcuts = json.array({}),
            desktop_sort_mode = mode,
            desktop_widget_server = show_server,
            desktop_widget_deploys = show_deploys,
        }
        return
    end
    local _, index = Tree.build {
        projects = snap and snap.projects,
        services = snap and snap.services,
        jobs = snap and snap.jobs,
        infra = InfraStore.items(),
    }
    local next_job_name = "—"
    local next_job_at = ""
    for _, summary in ipairs(snap.jobs or {}) do
        local scheduled = summary.job.next_run_at or ""
        if
            scheduled ~= "" and (next_job_at == "" or scheduled < next_job_at)
        then
            next_job_at = scheduled
            next_job_name = summary.job.name
        end
    end
    local shortcuts = {}
    local positions: Positions = saved.positions
    local occupied: { [number]: boolean } = {}
    local valid_pins: { Pin } = {}
    for _, pin in ipairs(pins) do
        local section_loaded = if pin.kind == "project"
                or pin.kind == "environment"
            then snap.projects ~= nil
            elseif
                pin.kind == "service" or pin.kind == "infra_link"
            then snap.services ~= nil
            elseif pin.kind == "job" then snap.jobs ~= nil
            else true
        if not section_loaded then
            table.insert(valid_pins, pin)
            continue
        end
        local found: Tree.Node? = nil
        for _, item in pairs(index) do
            if item.kind == pin.kind and item.ref == pin.ref then
                found = item
                break
            end
        end
        if found then
            table.insert(valid_pins, { kind = pin.kind, ref = pin.ref })
            local key = pin_key { kind = found.kind, ref = found.ref }
            local position = positions[key]
            if
                type(position) ~= "number"
                or position < 1
                or occupied[position]
            then
                position = 1
                while occupied[position] do
                    position += 1
                end
                positions[key] = position
            end
            occupied[position] = true
            table.insert(shortcuts, {
                id = found.path,
                kind = found.kind :: string,
                ref = found.ref,
                position = position,
                name = found.name,
                icon = icon(found.kind),
                tone = found.status_kind,
                modified_at = found.modified_at,
            })
        end
    end
    local active_positions: { [string]: boolean } = {}
    for _, pin in ipairs(valid_pins) do
        active_positions[pin_key(pin)] = true
    end
    for key in pairs(positions) do
        if not active_positions[key] then
            positions[key] = nil
        end
    end
    if #valid_pins ~= #pins then
        write(valid_pins, mode)
    end
    if mode == "name" then
        table.sort(shortcuts, function(a, b)
            return string.lower(a.name) < string.lower(b.name)
        end)
    elseif mode == "modified" then
        table.sort(shortcuts, function(a, b)
            return a.modified_at > b.modified_at
        end)
    end
    if mode ~= "free" then
        positions = {}
        for position, shortcut in ipairs(shortcuts) do
            positions[pin_key(shortcut)] = position
        end
    end
    local count = math.max(#shortcuts + 24, 24)
    for _, shortcut in ipairs(shortcuts) do
        count = math.max(count, shortcut.position)
    end
    local by_position = {}
    for _, shortcut in ipairs(shortcuts) do
        by_position[shortcut.position] = shortcut
    end
    local slots: { Slot } = json.array({})
    for position = 1, count do
        local shortcut = by_position[position]
        table.insert(slots, {
            slot_id = tostring(position),
            has_item = shortcut ~= nil,
            id = if shortcut then shortcut.id else "",
            kind = if shortcut then shortcut.kind else "",
            ref = if shortcut then shortcut.ref else "",
            name = if shortcut then shortcut.name else "",
            icon = if shortcut then shortcut.icon else "",
            tone = if shortcut then shortcut.tone else "muted",
        })
    end
    write(valid_pins, mode, positions)
    Stores.desktop.set {
        desktop_shortcuts = slots,
        desktop_sort_mode = mode,
        desktop_widget_server = show_server,
        desktop_widget_deploys = show_deploys,
        desktop_next_job = if next_job_at ~= ""
            then next_job_name .. " · " .. Time.date_day_month_hour_minute(
                next_job_at
            )
            else "—",
    }
end

function M.set_widget(name: string, visible: boolean | string): ()
    if name ~= "server" and name ~= "deploys" then
        return
    end
    local widgets = M.widgets()
    widgets[name] = visible == true or visible == "true"
    storage.set(widgets_key(), widgets)
    M.refresh()
    broadcast_layout_change()
end

function M.load_last_backup(): ()
    local api = State.api
    if not api then
        return
    end
    local ok, response = api:rpc_checked("ServerRecoverStatus")
    if not ok or type(response) ~= "table" or not response.ServerRecover then
        return
    end
    local latest_name = ""
    local latest_at = ""
    for _, service in ipairs(response.ServerRecover.services or {}) do
        local backup = service.latest_backup or ""
        if backup ~= "" and (latest_at == "" or backup > latest_at) then
            latest_at = backup
            latest_name = service.name
        end
    end
    Stores.desktop.set {
        desktop_last_backup = if latest_at ~= ""
            then latest_name .. " · " .. latest_at
            else "",
    }
end

function M.pin(kind: string, ref: string): ()
    local pins = layout().pins
    for _, pin in ipairs(pins) do
        if pin.kind == kind and pin.ref == ref then
            M.refresh()
            broadcast_layout_change()
            return
        end
    end
    table.insert(pins, { kind = kind, ref = ref })
    write(pins)
    M.refresh()
    broadcast_layout_change()
end

function M.remove(kind: string, ref: string): ()
    local pins = layout().pins
    for i = #pins, 1, -1 do
        if pins[i].kind == kind and pins[i].ref == ref then
            table.remove(pins, i)
        end
    end
    write(pins)
    M.refresh()
    broadcast_layout_change()
end

function M.move(kind: string, ref: string, direction: number): ()
    local pins = layout().pins
    local from = 0
    for i, pin in ipairs(pins) do
        if pin.kind == kind and pin.ref == ref then
            from = i
            break
        end
    end
    local to = math.max(1, math.min(#pins, from + direction))
    if from == 0 or from == to then
        return
    end
    local pin = table.remove(pins, from)
    if not pin then
        return
    end
    table.insert(pins, to, pin)
    local positions = layout().positions
    local left = pins[to]
    local right = pins[if direction > 0 then to - 1 else to + 1]
    if left and right then
        local left_key = pin_key(left)
        local right_key = pin_key(right)
        local left_position = positions[left_key] or to
        positions[left_key] = positions[right_key]
            or (if direction > 0 then to - 1 else to + 1)
        positions[right_key] = left_position
    end
    write(pins, "free", positions)
    M.refresh()
    broadcast_layout_change()
end

function M.set_sort(mode: string): ()
    if mode ~= "free" and mode ~= "name" and mode ~= "modified" then
        return
    end
    local pins = layout().pins
    write(pins, mode)
    M.refresh()
    broadcast_layout_change()
end

function M.reorder(order_json: string): ()
    local ok, ids = pcall(json.decode, order_json)
    if not ok or type(ids) ~= "table" then
        return
    end
    local old_order: { string } = {}
    for position, _ in ipairs(Stores.desktop.desktop_shortcuts or {}) do
        old_order[position] = tostring(position)
    end
    local dragged: string? = nil
    local target_position = 0
    local function without(list: { unknown }, skip: number): { string }
        local out: { string } = {}
        for position, value in ipairs(list) do
            if position ~= skip then
                table.insert(out, tostring(value))
            end
        end
        return out
    end
    for source = 1, #old_order do
        local before = without(old_order, source)
        for target = 1, #ids do
            if
                tostring(ids[target]) == old_order[source]
                and target ~= source
                and table.concat(before, "|")
                    == table.concat(without(ids, target), "|")
            then
                dragged = old_order[source]
                target_position = target
                break
            end
        end
        if dragged then
            break
        end
    end
    if not dragged or target_position == 0 then
        return
    end
    local saved = layout()
    local pins, positions = saved.pins, saved.positions
    local source_position = tonumber(dragged)
    if not source_position then
        return
    end
    local source_slot = Stores.desktop.desktop_shortcuts[source_position]
    if not source_slot or not source_slot.has_item then
        return
    end
    local source_key = pin_key(source_slot)
    local target_slot = Stores.desktop.desktop_shortcuts[target_position]
    local target_key = if target_slot and target_slot.has_item
        then pin_key(target_slot)
        else nil
    positions[source_key] = target_position
    if target_key then
        positions[target_key] = source_position
    end
    write(pins, "free", positions)
    M.refresh()
    broadcast_layout_change()
end

return M
