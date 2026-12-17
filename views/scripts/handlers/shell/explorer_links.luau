--!strict
-- handlers/shell/explorer_links.luau — "abrir este projeto/serviço/job" a
-- partir de qualquer tela. No Explorador, navega a aba atual; nas outras
-- janelas, abre uma do Explorador no item.

local Stores = require("../../infra/screen_stores")
local MiniApps = require("mini_apps")

local M = {}

type Open = (kind: string, ref: string, tab_name: string?) -> ()

-- Quem navega o Explorador: ele se registra ao carregar (requerê-lo daqui
-- fecharia um ciclo com as telas que ele abre).
local open_in_explorer: Open? = nil

function M.register(open: Open): ()
    open_in_explorer = open
end

function M.open(kind: string, ref: string, tab_name: string?): ()
    if Stores.navigation.view == "explorer" and open_in_explorer then
        open_in_explorer(kind, ref, tab_name)
        return
    end
    MiniApps.open_explorer(kind .. "|" .. ref .. "|" .. (tab_name or ""))
end

return M
