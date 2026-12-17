--!strict
-- handlers/shell/explorer_tabs.luau — as abas do Explorador. Cada uma guarda
-- o próprio lugar, histórico, seleção, vista e pastas abertas; o store só tem
-- a aba ativa. Os dados (a árvore) são um só para todas, então uma mudança
-- aparece em qualquer aba que mostre o item.

local Stores = require("../../infra/screen_stores")

local M = {}

local MAX_HISTORY = 50

export type Tab = {
    id: string,
    location: string,
    row: string,
    selection: { string },
    opened: string,
    mode: string,
    sort_mode: string,
    detail_tab: string,
    back: { string },
    forward: { string },
}

local sequence = 1

local function new_tab(location: string): Tab
    local id = tostring(sequence)
    sequence += 1
    return {
        id = id,
        location = location,
        row = "",
        selection = {},
        opened = "",
        mode = "icons",
        sort_mode = "name",
        detail_tab = "",
        back = {},
        forward = {},
    }
end

local tabs: { Tab } = { new_tab("") }
local active = 1

function M.list(): { Tab }
    return tabs
end

function M.current(): Tab
    return tabs[active]
end

--- Guarda na aba o que o store mostra agora.
function M.save(): ()
    local tab = tabs[active]
    local explorer = Stores.explorer
    tab.location = explorer.explorer_selected or ""
    tab.row = explorer.explorer_row or ""
    tab.selection = explorer.explorer_selection or {}
    tab.opened = explorer.explorer_open or ""
    tab.mode = explorer.explorer_mode or "icons"
    tab.sort_mode = explorer.explorer_sort_mode or "name"
end

local function restore(): ()
    local tab = tabs[active]
    Stores.explorer.set {
        explorer_selected = tab.location,
        explorer_row = tab.row,
        explorer_selection = json.array(tab.selection),
        explorer_open = tab.opened,
        explorer_mode = tab.mode,
        explorer_sort_mode = tab.sort_mode,
    }
end

--- Abre uma aba ao lado da atual e vai para ela, com a vista e as pastas
--- abertas da atual.
function M.open(location: string): ()
    M.save()
    local from = tabs[active]
    local tab = new_tab(location)
    tab.opened = from.opened
    tab.mode = from.mode
    tab.sort_mode = from.sort_mode
    active += 1
    table.insert(tabs, active, tab)
    restore()
end

local function position_of(id: string): number?
    for position, tab in ipairs(tabs) do
        if tab.id == id then
            return position
        end
    end
    return nil
end

--- `true` se trocou de aba.
function M.switch(id: string): boolean
    local position = position_of(id)
    if not position or position == active then
        return false
    end
    M.save()
    active = position
    restore()
    return true
end

--- Fecha uma aba (a última fica: ver explorer.close_tab). `true` se a aba
--- ativa mudou.
function M.close(id: string): boolean
    local position = position_of(id)
    if not position or #tabs == 1 then
        return false
    end
    M.save()
    table.remove(tabs, position)
    local was_active = position == active
    if position < active or active > #tabs then
        active -= 1
    end
    restore()
    return was_active
end

--- Registra a saída de `location` (antes de navegar).
function M.remember(location: string): ()
    local tab = tabs[active]
    table.insert(tab.back, location)
    if #tab.back > MAX_HISTORY then
        table.remove(tab.back, 1)
    end
    tab.forward = {}
end

local function step(
    from: { string },
    to: { string },
    current: string,
    exists: (location: string) -> boolean
): string?
    while #from > 0 do
        local location = table.remove(from) :: string
        if location ~= current and exists(location) then
            table.insert(to, current)
            return location
        end
    end
    return nil
end

--- O lugar anterior (os que deixaram de existir são pulados), ou nil.
function M.back(
    current: string,
    exists: (location: string) -> boolean
): string?
    local tab = tabs[active]
    return step(tab.back, tab.forward, current, exists)
end

function M.forward(
    current: string,
    exists: (location: string) -> boolean
): string?
    local tab = tabs[active]
    return step(tab.forward, tab.back, current, exists)
end

return M
