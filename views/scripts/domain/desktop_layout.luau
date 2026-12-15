-- Atalhos e ordenação da área de trabalho são preferências do cliente.
local Stores = require("../infra/screen_stores")
local State = require("../infra/state")
local InfraStore = require("./infra_store")
local Tree = require("../presentation/explorer_tree")
local Time = require("../presentation/time")
local Trace = require("../infra/pin_trace")

local M = {}

export type Pin = { kind: string, ref: string }

local function pins_text(pins: { any }): string
    local parts = {}
    for _, pin in ipairs(pins) do
        table.insert(parts, tostring(pin.kind) .. "=" .. tostring(pin.ref))
    end
    return "[" .. table.concat(parts, ", ") .. "]"
end

local function storage_key(): string
    local address = tostring(Stores.api.api_url or "servidor")
    return "desktop_layout:" .. string.gsub(address, "[^%w%-_.]", "_")
end

local function broadcast_layout_change(): ()
    Trace.log(
        "broadcast_layout_change key=" .. storage_key() .. " layout=" .. json.encode(storage.get(storage_key()))
    )
    broadcast("desktop_layout_changed", {
        server = tostring(Stores.api.api_url or ""),
        layout = storage.get(storage_key()),
    })
end

function M.receive(payload: any): ()
    Trace.log(
        "receive server="
            .. tostring(type(payload) == "table" and payload.server or payload)
            .. " pins="
            .. tostring(type(payload) == "table" and type(payload.layout) == "table" and pins_text(payload.layout.pins or {}) or "?")
    )
    if type(payload) ~= "table" or payload.server ~= tostring(Stores.api.api_url or "") then
        Trace.log("receive: servidor diferente, ignora")
        return
    end
    if type(payload.layout) == "table" then
        storage.set(storage_key(), payload.layout)
    end
    M.refresh()
end

local function read(): { any }
    local value = storage.get(storage_key())
    return if type(value) == "table" and type(value.pins) == "table"
        then value.pins
        else {}
end

local function write(
    pins: { any },
    sort_mode: string?,
    positions: { [string]: number }?
): ()
    local saved = storage.get(storage_key())
    local mode = sort_mode
        or (if type(saved) == "table" then saved.sort_mode else nil)
        or "free"
    storage.set(storage_key(), {
        pins = pins,
        sort_mode = mode,
        positions = positions
            or (if type(saved) == "table" and type(saved.positions) == "table"
                then saved.positions
                else {}),
    })
end

local function layout(): ({ any }, string, { [string]: number })
    local value = storage.get(storage_key())
    if type(value) ~= "table" then
        return {}, "free", {}
    end
    local mode = if value.sort_mode == "name" or value.sort_mode == "modified"
        then value.sort_mode
        else "free"
    return if type(value.pins) == "table" then value.pins else {}, mode,
        if type(value.positions) == "table" then value.positions else {}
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
    local pins, mode = layout()
    local widget_prefs = storage.get(storage_key() .. ":widgets")
    local show_server = type(widget_prefs) ~= "table"
        or widget_prefs.server ~= false
    local show_deploys = type(widget_prefs) ~= "table"
        or widget_prefs.deploys ~= false
    local snap = State.snap
    Trace.log(
        "refresh snap=" .. tostring(snap ~= nil) .. " key=" .. storage_key() .. " pins=" .. pins_text(pins)
    )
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
        if scheduled ~= "" and (next_job_at == "" or scheduled < next_job_at) then
            next_job_at = scheduled
            next_job_name = summary.job.name
        end
    end
    local shortcuts = {}
    local saved_layout = storage.get(storage_key())
    local positions: { [string]: number } = if type(saved_layout) == "table"
        and type(saved_layout.positions) == "table"
        then saved_layout.positions
        else {}
    local occupied: { [number]: boolean } = {}
    local valid_pins = {}
    for _, pin in ipairs(pins) do
        local section_loaded = if pin.kind == "project" or pin.kind == "environment"
            then snap.projects ~= nil
            elseif pin.kind == "service" or pin.kind == "infra_link"
            then snap.services ~= nil
            elseif pin.kind == "job"
            then snap.jobs ~= nil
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
        Trace.log(
            "refresh pin " .. tostring(pin.kind) .. "=" .. tostring(pin.ref) .. " found=" .. tostring(found ~= nil)
        )
        if found then
            table.insert(valid_pins, { kind = pin.kind, ref = pin.ref })
            local pin_key = tostring(found.kind) .. "#" .. tostring(#found.ref) .. ":" .. found.ref
            local position = positions[pin_key]
            if type(position) ~= "number" or position < 1 or occupied[position] then
                position = 1
                while occupied[position] do
                    position += 1
                end
                positions[pin_key] = position
            end
            occupied[position] = true
            table.insert(shortcuts, {
                id = found.path,
                kind = found.kind,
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
        active_positions[tostring(pin.kind) .. "#" .. tostring(#pin.ref) .. ":" .. pin.ref] = true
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
            positions[tostring(shortcut.kind) .. "#" .. tostring(#shortcut.ref) .. ":" .. shortcut.ref] = position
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
    local slots = json.array({})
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
            then next_job_name .. " · " .. Time.date_day_month_hour_minute(next_job_at)
            else "—",
    }
end

function M.set_widget(name: string, visible: boolean | string): ()
    if name ~= "server" and name ~= "deploys" then
        return
    end
    local prefs = storage.get(storage_key() .. ":widgets")
    if type(prefs) ~= "table" then
        prefs = { server = true, deploys = true }
    end
    local enabled = visible == true or visible == "true"
    prefs[name] = enabled
    storage.set(storage_key() .. ":widgets", prefs)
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
            else "Nenhum backup encontrado",
    }
end

function M.pin(kind: string, ref: string): ()
    Trace.log("pin " .. tostring(kind) .. "=" .. tostring(ref) .. " key=" .. storage_key())
    local pins = read()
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
    local pins = read()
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
    local pins = read()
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
    table.insert(pins, to, pin)
    local _, _, positions = layout()
    local left = pins[to]
    local right = pins[if direction > 0 then to - 1 else to + 1]
    if left and right then
        local left_key = tostring(left.kind) .. "#" .. tostring(#left.ref) .. ":" .. left.ref
        local right_key = tostring(right.kind) .. "#" .. tostring(#right.ref) .. ":" .. right.ref
        local left_position = positions[left_key] or to
        positions[left_key] = positions[right_key] or (if direction > 0 then to - 1 else to + 1)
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
    local pins = read()
    write(pins, mode)
    M.refresh()
    broadcast_layout_change()
end

function M.reorder(order_json: string): ()
    local ok, ids = pcall(json.decode, order_json)
    if not ok or type(ids) ~= "table" then
        return
    end
    local old_order = {}
    for position, _ in ipairs(Stores.desktop.desktop_shortcuts or {}) do
        old_order[position] = tostring(position)
    end
    local dragged: string? = nil
    local target_position = 0
    local function without(list: { any }, skip: number): { string }
        local out = {}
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
            if tostring(ids[target]) == old_order[source]
                and target ~= source
                and table.concat(before, "|") == table.concat(without(ids, target), "|")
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
    local pins, _, positions = layout()
    local source_position = tonumber(dragged)
    if not source_position then
        return
    end
    local source_slot = Stores.desktop.desktop_shortcuts[source_position]
    if not source_slot or not source_slot.has_item then
        return
    end
    local source_key = tostring(source_slot.kind) .. "#" .. tostring(#source_slot.ref) .. ":" .. source_slot.ref
    local target_slot = Stores.desktop.desktop_shortcuts[target_position]
    local target_key = if target_slot and target_slot.has_item
        then tostring(target_slot.kind) .. "#" .. tostring(#target_slot.ref) .. ":" .. target_slot.ref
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
