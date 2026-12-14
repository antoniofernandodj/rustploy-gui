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

-- Voltar uma visão: Backspace, Alt+← e o botão "voltar" do mouse (o motor
-- chama `on_back` quando a pilha de telas dele está vazia, que é sempre o caso
-- aqui).
function M.on_back(): ()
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
