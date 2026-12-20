--!strict
-- handlers/shell/desktop_layout.luau — a área de trabalho: os atalhos fixados
-- e os widgets numa grade só, a ordem e a posição de cada um. É preferência
-- deste computador: mora no `storage`, por servidor, e o daemon não a conhece.
local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local Helpers = require("../../support/helpers")
local InfraStore = require("../../domain/infra_store")
local Tree = require("../../presentation/explorer_tree")
local Grid = require("../../presentation/grid_layout")
local Time = require("../../presentation/time")
local Util = require("../../presentation/util")
local ExplorerLayout = require("explorer_layout")

local M = {}

export type Pin = { kind: string, ref: string }
--- O que uma janela manda às outras quando as preferências mudam.
export type Payload = { server: string, layout: unknown, explorer: unknown }
type Layout = {
    version: number,
    sort_mode: string,
    pins: { Pin },
    widgets: { [string]: boolean },
    positions: Grid.Positions,
}

-- Um item da grade: um atalho ou um widget.
type Item = {
    key: string,
    is_widget: boolean,
    kind: string,
    ref: string,
    name: string,
    icon: string,
    tone: string,
    modified_at: string,
    width: number,
    height: number,
    -- Quanto do topo arrasta, em px (nil = o item todo).
    handle: number?,
    column: number?,
    row: number?,
}

local VERSION = 1
-- Antes da versão 1 a posição era um número corrido numa área que, na janela
-- de tamanho padrão, mostrava oito atalhos por linha.
local LEGACY_COLUMNS = 8
-- Quantas colunas cabem na janela de tamanho padrão; a `surface` diz o número
-- de verdade a cada arrasto.
local DEFAULT_COLUMNS = 11

-- Os widgets, na ordem da tela. Sem posição gravada, ficam à direita.
local WIDGETS: {
    {
        name: string,
        width: number,
        height: number,
        cell: Grid.Cell,
    }
} =
    {
        {
            name = "server",
            width = 4,
            height = 2,
            cell = { column = 8, row = 1 },
        },
        {
            name = "deploys",
            width = 4,
            height = 2,
            cell = { column = 8, row = 3 },
        },
    }
local WIDGET_HANDLE = 40

local columns = DEFAULT_COLUMNS

-- A chave de um atalho no mapa de posições.
local function pin_key(pin: Pin): string
    return string.format("%s#%d:%s", pin.kind, #pin.ref, pin.ref)
end

local function storage_key(): string
    local address = tostring(Stores.api.api_url or "servidor")
    return "desktop_layout:" .. string.gsub(address, "[^%w%-_.]", "_")
end

-- O `storage` é um arquivo por janela: quem muda o layout manda tudo o que é
-- preferência, e as outras janelas gravam a sua cópia.
function M.payload(): Payload
    return {
        server = tostring(Stores.api.api_url or ""),
        layout = storage.get(storage_key()),
        explorer = ExplorerLayout.saved(),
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
    ExplorerLayout.restore(sent.explorer)
    M.refresh()
end

-- O layout salvo, com o padrão no que faltar. O de antes da versão 1 é lido e
-- convertido: os widgets moravam numa chave à parte.
local function layout(): Layout
    local saved = Helpers.fields(storage.get(storage_key()))
    local widgets = Helpers.fields(
        if type(saved.widgets) == "table"
            then saved.widgets
            else storage.get(storage_key() .. ":widgets")
    )
    local pins: { Pin } = {}
    local listed: { [string]: boolean } = {}
    if type(saved.pins) == "table" then
        for _, value in ipairs(saved.pins :: { unknown }) do
            local pin = {
                kind = Helpers.text_field(value, "kind"),
                ref = Helpers.text_field(value, "ref"),
            }
            local key = pin_key(pin)
            if pin.kind ~= "" and not listed[key] then
                listed[key] = true
                table.insert(pins, pin)
            end
        end
    end
    local mode = saved.sort_mode
    return {
        version = VERSION,
        sort_mode = if mode == "name" or mode == "modified"
            then mode
            else "free",
        pins = pins,
        widgets = {
            server = widgets.server ~= false,
            deploys = widgets.deploys ~= false,
        },
        positions = Grid.read(saved.positions, LEGACY_COLUMNS),
    }
end

local function save(changed: Layout): ()
    storage.set(storage_key(), changed)
end

local function save_and_tell(changed: Layout): ()
    save(changed)
    M.refresh()
    broadcast_layout_change()
end

-- Quais widgets aparecem.
function M.widgets(): { [string]: boolean }
    return layout().widgets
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

type Found = { name: string, tone: string, modified_at: string }

-- Se a lista de onde o atalho sai já chegou do servidor. Antes disso, um item
-- ausente não é um item excluído.
local function is_loaded(pin: Pin): boolean
    local snap = State.snap
    if not snap then
        return false
    elseif pin.kind == "project" or pin.kind == "environment" then
        return snap.projects ~= nil
    elseif pin.kind == "job" then
        return snap.jobs ~= nil
    elseif pin.kind == "infra_item" and not InfraStore.is_loaded() then
        return false
    end
    return snap.services ~= nil
end

-- Um item da Infra é um serviço: a lista da Infra só vem com a tela dela ou o
-- Explorador abertos, e o atalho não espera por isso.
local function find_infra_service(ref: string): Found?
    for _, entry in ipairs((State.snap and State.snap.services) or {}) do
        if entry.service.id == ref then
            return {
                name = entry.service.spec.name,
                tone = Util.status_kind(entry.service.status),
                modified_at = entry.service.updated_at or "",
            }
        end
    end
    return nil
end

local function find(index: Tree.Index, pin: Pin): Found?
    for _, node in pairs(index) do
        if node.kind == pin.kind and node.ref == pin.ref then
            return {
                name = node.name,
                tone = node.status_kind,
                modified_at = node.modified_at,
            }
        end
    end
    return if pin.kind == "infra_item"
        then find_infra_service(pin.ref)
        else nil
end

local function shortcut_items(saved: Layout): ({ Item }, { Pin })
    local snap = State.snap
    local _, index = Tree.build {
        projects = snap and snap.projects,
        services = snap and snap.services,
        jobs = snap and snap.jobs,
        infra = InfraStore.items(),
    }
    local items: { Item } = {}
    local kept: { Pin } = {}
    for _, pin in ipairs(saved.pins) do
        local found = find(index, pin)
        if found or not is_loaded(pin) then
            table.insert(kept, pin)
        end
        if found then
            local key = pin_key(pin)
            local cell = saved.positions[key]
            table.insert(items, {
                key = key,
                is_widget = false,
                kind = pin.kind,
                ref = pin.ref,
                name = found.name,
                icon = icon(pin.kind),
                tone = if found.tone ~= "" then found.tone else "none",
                modified_at = found.modified_at,
                width = 1,
                height = 1,
                column = cell and cell.column,
                row = cell and cell.row,
            })
        end
    end
    if saved.sort_mode ~= "free" then
        table.sort(items, function(left, right)
            if saved.sort_mode == "modified" then
                return left.modified_at > right.modified_at
            end
            return string.lower(left.name) < string.lower(right.name)
        end)
        -- Em ordem, os atalhos preenchem as células livres; a posição gravada
        -- continua guardada para a ordem livre.
        for _, item in ipairs(items) do
            item.column, item.row = nil, nil
        end
    end
    return items, kept
end

local function widget_items(saved: Layout): { Item }
    local items: { Item } = {}
    for _, widget in ipairs(WIDGETS) do
        if saved.widgets[widget.name] then
            local key = "widget:" .. widget.name
            local cell = saved.positions[key] or widget.cell
            table.insert(items, {
                key = key,
                is_widget = true,
                kind = widget.name,
                ref = "",
                name = "",
                icon = "",
                tone = "none",
                modified_at = "",
                width = widget.width,
                height = widget.height,
                handle = WIDGET_HANDLE,
                column = cell.column,
                row = cell.row,
            })
        end
    end
    return items
end

-- O próximo job agendado: "limpeza · 20/12 03:00".
local function next_job(): string
    local next_name = ""
    local next_at = ""
    for _, summary in ipairs((State.snap and State.snap.jobs) or {}) do
        local scheduled = summary.job.next_run_at or ""
        if scheduled ~= "" and (next_at == "" or scheduled < next_at) then
            next_at = scheduled
            next_name = summary.job.name
        end
    end
    if next_at == "" then
        return "—"
    end
    return next_name .. " · " .. Time.date_day_month_hour_minute(next_at)
end

function M.refresh(): ()
    local saved = layout()
    local shortcuts, kept = shortcut_items(saved)
    -- Um atalho de algo que foi excluído sai de vez, com a posição.
    if #kept ~= #saved.pins then
        local known: { [string]: boolean } = {}
        for _, pin in ipairs(kept) do
            known[pin_key(pin)] = true
        end
        for _, pin in ipairs(saved.pins) do
            if not known[pin_key(pin)] then
                saved.positions[pin_key(pin)] = nil
            end
        end
        saved.pins = kept
        save(saved)
    end
    -- Os widgets vêm antes: um atalho sem posição não toma a célula deles.
    local items = widget_items(saved)
    for _, item in ipairs(shortcuts) do
        table.insert(items, item)
    end
    Stores.desktop.set {
        desktop_items = json.array(items),
        desktop_sort_mode = saved.sort_mode,
        desktop_widget_server = saved.widgets.server,
        desktop_widget_deploys = saved.widgets.deploys,
        desktop_next_job = next_job(),
    }
end

function M.set_widget(name: string, visible: boolean | string): ()
    if name ~= "server" and name ~= "deploys" then
        return
    end
    local saved = layout()
    saved.widgets[name] = visible == true or visible == "true"
    save_and_tell(saved)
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

--- Fixa vários de uma vez; os que já estão na área de trabalho ficam como
--- estão.
function M.pin_all(pins: { Pin }): ()
    local saved = layout()
    local listed: { [string]: boolean } = {}
    for _, pin in ipairs(saved.pins) do
        listed[pin_key(pin)] = true
    end
    for _, pin in ipairs(pins) do
        if not listed[pin_key(pin)] then
            listed[pin_key(pin)] = true
            table.insert(saved.pins, { kind = pin.kind, ref = pin.ref })
        end
    end
    save_and_tell(saved)
end

function M.pin(kind: string, ref: string): ()
    M.pin_all { { kind = kind, ref = ref } }
end

function M.remove(kind: string, ref: string): ()
    local saved = layout()
    local key = pin_key { kind = kind, ref = ref }
    for position = #saved.pins, 1, -1 do
        if pin_key(saved.pins[position]) == key then
            table.remove(saved.pins, position)
        end
    end
    saved.positions[key] = nil
    save_and_tell(saved)
end

local function published(): { Item }
    local items: unknown = Stores.desktop.desktop_items
    return if type(items) == "table" then items :: { Item } else {}
end

--- Os mesmos itens como a grade os lê: só a chave e o tamanho.
local function blocks(): { Grid.Block }
    local items: unknown = published()
    return items :: { Grid.Block }
end

--- Um item foi solto noutra célula: quem estava ali é empurrado, e a ordem
--- passa a ser a livre.
function M.move_item(move: Grid.Move): ()
    columns = math.max(move.columns, 1)
    local saved = layout()
    local after = Grid.drop(
        blocks(),
        Grid.read(move.positions),
        move.key,
        { column = move.column, row = move.row },
        columns
    )
    for key, cell in pairs(after) do
        saved.positions[key] = cell
    end
    saved.sort_mode = "free"
    save_and_tell(saved)
end

--- "Mover para a esquerda/direita" do menu de um atalho: uma célula.
function M.move(kind: string, ref: string, direction: number): ()
    local key = pin_key { kind = kind, ref = ref }
    local cells: Grid.Positions = {}
    for _, item in ipairs(published()) do
        if item.column and item.row then
            cells[item.key] = { column = item.column, row = item.row }
        end
    end
    local now = Grid.place(blocks(), cells, columns)
    local at = now[key]
    if not at then
        return
    end
    local target = { column = at.column + direction, row = at.row }
    if target.column < 1 then
        if at.row == 1 then
            return
        end
        target = { column = columns, row = at.row - 1 }
    elseif target.column > columns then
        target = { column = 1, row = at.row + 1 }
    end
    M.move_item {
        key = key,
        column = target.column,
        row = target.row,
        columns = columns,
        order = {},
        positions = now,
    }
end

function M.set_sort(mode: string): ()
    if mode ~= "free" and mode ~= "name" and mode ~= "modified" then
        return
    end
    local saved = layout()
    saved.sort_mode = mode
    save_and_tell(saved)
end

return M
