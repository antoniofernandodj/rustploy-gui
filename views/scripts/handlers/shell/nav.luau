--!strict
--!nolint FunctionUnused
-- handlers/shell/nav.luau — navegação da sidebar/tabs.

local Screens = require("../../infra/screen_stores")
local History = require("history")
local Services = require("../services/services")
local Infra = require("../../presentation/infra_view")

local M = {}

function M.goto_view(view: string): ()
    if
        (Screens.navigation.view or "") ~= view
        or (Screens.selection_service.selected_service or "") ~= ""
    then
        History.push()
    end
    Screens.navigation.view = view
    Screens.selection_service.selected_service = ""
end

function M.nav_infra(): ()
    M.goto_view("infra")
    Infra.load()
end

function M.nav_projects(): ()
    M.goto_view("projects")
    Screens.selection_project.selected_project_id = ""
end

-- Voltar uma visão: Backspace, Alt+← e o botão "voltar" do mouse (o motor
-- chama `on_back` quando a pilha de telas dele está vazia, que é sempre o caso
-- aqui).
function M.on_back(): ()
    History.back()
end

-- Genérico p/ NavItem que usa action="nav" com value=target (se algum usar).
function nav(view: string?): ()
    if view then
        M.goto_view(view)
    end
end

function M.deploy_tab(tab_name: string): () end

-- Abas do service detail e do healthcheck kind.
function tab(tab_name: string): ()
    Screens.navigation.tab = tab_name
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
