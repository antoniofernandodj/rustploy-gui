--!strict
-- handlers/shell/explorer_links.luau — "abrir este projeto/serviço/job" a
-- partir de qualquer tela. No Explorador, navega a aba atual; na área de
-- trabalho e nos outros mini-apps, que não desenham essas telas, abre uma
-- janela do Explorador no item.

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

--- `true` se o Explorador cuidou do pedido (quem chamou não muda de visão).
function M.follow(kind: string, ref: string, tab_name: string?): boolean
    local view = Stores.navigation.view or ""
    if view == "explorer" and open_in_explorer then
        open_in_explorer(kind, ref, tab_name)
        return true
    end
    if
        MiniApps.is_mini_app()
        or (view == "desktop" and Stores.navigation.screen == "shell")
    then
        MiniApps.open_explorer(
            kind .. "|" .. ref .. "|" .. (tab_name or "")
        )
        return true
    end
    return false
end

return M
