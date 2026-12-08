--!strict
-- Filtros das listas (Runtime e Volumes). Quem monta a lista lê daqui; o
-- ViewModel do checkbox grava aqui e pede a remontagem.

local M = {}
local values: { [string]: boolean } = {}

function M.on(name: string): boolean
    return values[name] == true
end

function M.set(name: string, value: boolean): ()
    values[name] = value
end

return M
