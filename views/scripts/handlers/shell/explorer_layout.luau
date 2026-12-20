--!strict
-- handlers/shell/explorer_layout.luau — onde cada item de uma pasta do
-- Explorador fica na grade. É preferência deste computador: mora no `storage`,
-- por servidor e por pasta, e as outras janelas a recebem por broadcast.

local Stores = require("../../infra/screen_stores")
local Helpers = require("../../support/helpers")
local Grid = require("../../presentation/grid_layout")

local M = {}

-- O que uma janela manda às outras: a pasta que mudou.
export type Change = {
    server: string,
    parent: string,
    cells: { [string]: Grid.Cell },
}

local function server(): string
    return tostring(Stores.api.api_url or "")
end

local function grid_key(): string
    return "explorer_grid:" .. (string.gsub(server(), "[^%w%-_.]", "_"))
end

--- As pastas arrumadas deste servidor, como estão gravadas: pasta → item →
--- célula.
function M.saved(): { [string]: unknown }
    local saved: unknown = storage.get(grid_key())
    return Helpers.fields(saved)
end

--- Uma janela nova parte das pastas já arrumadas de quem a abriu.
function M.restore(saved: unknown): ()
    local folders = Helpers.fields(saved)
    if next(folders) ~= nil then
        storage.set(grid_key(), folders)
    end
end

--- A célula de cada item da pasta, pelo id dele (que sobrevive a um nome
--- novo).
function M.cells(parent: string): Grid.Positions
    return Grid.read(M.saved()[parent])
end

local function write(parent: string, cells: Grid.Positions): ()
    local folders = M.saved()
    folders[parent] = cells
    storage.set(grid_key(), folders)
end

function M.save(parent: string, cells: Grid.Positions): ()
    write(parent, cells)
    local change: Change =
        { server = server(), parent = parent, cells = cells }
    broadcast("explorer_layout_changed", change)
end

--- Outra janela arrumou uma pasta. Diz se a mensagem era para este servidor.
function M.receive(payload: unknown): boolean
    local sent = Helpers.fields(payload)
    if sent.server ~= server() or type(sent.cells) ~= "table" then
        return false
    end
    write(tostring(sent.parent or ""), Grid.read(sent.cells))
    return true
end

return M
