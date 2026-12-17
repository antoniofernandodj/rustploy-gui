--!strict
--!nolint FunctionUnused
-- handlers/shell/nav.luau — a visão de cada janela e as abas do serviço.

local Stores = require("../../infra/screen_stores")
local Services = require("../services/services")
local Infra = require("../../presentation/infra_view")

local M = {}

--- Mostra a visão de um mini-app, com o que ela precisa carregar ao entrar.
function M.open_view(view: string): ()
    Stores.navigation.set("view", view)
    if view == "infra" then
        Infra.load()
    elseif view == "volumes" then
        require("../services/volumes").load()
    elseif view == "settings" then
        Stores.settings.set { settings_tab = "web" }
        -- Mesma ação do botão "Refresh git list": a aba Sync precisa da lista
        -- já carregada.
        require("../settings/settings").git_provider_refresh_list()
        require("../settings/recover").load()
        require("../settings/recovery_key").load()
        require("../settings/server_settings").load()
    elseif view == "ingress" then
        -- As rotas próprias não vêm no snapshot: busca ao entrar na tela.
        local State = require("../../infra/state")
        if State.api then
            require("../../domain/routes_store").publish_list(
                Stores.ingress,
                State.api,
                State.snap
            )
        end
    elseif view == "explorer" then
        require("explorer").enter()
    end
end

--- Backspace, Alt+← e o botão "voltar" do mouse: só o Explorador tem aonde
--- voltar.
function M.on_back(): ()
    if
        Stores.navigation.view == "explorer"
        and Stores.explorer.explorer_properties == ""
    then
        require("explorer").back()
    end
end

-- Abas do detalhe do serviço (comando `tab` do service.vm).
function M.tab(tab_name: string): ()
    Stores.navigation.set("tab", tab_name)
    if tab_name == "dados" then
        Services.data_load()
    end
end

return M
