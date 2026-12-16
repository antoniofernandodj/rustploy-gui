--!strict
--!nolint FunctionUnused
-- handlers/shell/nav.luau — navegação da sidebar/tabs.

local Stores = require("../../infra/screen_stores")
local History = require("history")
local Services = require("../services/services")
local Infra = require("../../presentation/infra_view")

local M = {}

function M.goto_view(view: string): ()
    if
        (Stores.navigation.view or "") ~= view
        or (Stores.selection_service.selected_service or "") ~= ""
    then
        History.push()
    end
    Stores.navigation.set("view", view)
    Stores.selection_service.set { selected_service = "" }
end

function M.nav_infra(): ()
    M.goto_view("infra")
    Infra.load()
end

function M.nav_projects(): ()
    M.goto_view("projects")
    Stores.selection_project.set { selected_project_id = "" }
end

-- Abre uma visão global com o que ela precisa carregar ao entrar: o mesmo
-- caminho da sidebar e das pastas do sistema do Explorador.
function M.open_view(view: string): ()
    if view == "infra" then
        M.nav_infra()
        return
    elseif view == "projects" then
        M.nav_projects()
        return
    end
    M.goto_view(view)
    if view == "volumes" then
        require("../services/volumes").load()
    elseif view == "settings" then
        Stores.settings.set { settings_tab = "web" }
        -- Mesma ação do botão "Refresh git list": a aba Sync precisa da lista
        -- já carregada.
        require("../settings/settings").git_provider_refresh_list()
        require("../settings/recover").load()
        require("../settings/recovery_key").load()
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

-- Voltar uma visão: Backspace, Alt+← e o botão "voltar" do mouse (o motor
-- chama `on_back` quando a pilha de telas dele está vazia, que é sempre o caso
-- aqui).
function M.on_back(): ()
    if
        Stores.navigation.view == "explorer"
        and (
            Stores.explorer.explorer_properties ~= ""
            or require("explorer").back()
        )
    then
        return
    end
    History.back()
end

function M.deploy_tab(tab_name: string): () end

-- Abas do detalhe do serviço (comando `tab` do service.vm).
function M.tab(tab_name: string): ()
    Stores.navigation.set("tab", tab_name)
    if tab_name == "dados" then
        Services.data_load()
    end
end

-- Órfão desde que a aba virou <tabbar>: a barra grava o tipo do
-- healthcheck sozinha.
--
-- function hckind(k: string): ()
--     form.healthcheck_kind = k
-- end

return M
