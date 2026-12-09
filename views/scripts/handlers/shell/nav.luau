--!strict
--!nolint FunctionUnused
-- handlers/shell/nav.luau — navegação da sidebar/tabs.

local History = require("history")
local Services = require("../services/services")
local Infra = require("../../presentation/infra_view")

local M = {}

function M.goto_view(view: string): ()
    if (ctx.view or "") ~= view or (ctx.selected_service or "") ~= "" then
        History.push()
    end
    ctx.view = view
    ctx.selected_service = ""
end

function M.nav_infra(): ()
    M.goto_view("infra")
    Infra.load()
end

function M.nav_projects(): ()
    M.goto_view("projects")
    ctx.selected_project_id = ""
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

function M.deploy_tab(tab_name: string): ()
    ctx.deploy_tab = tab_name
end

-- Abas do service detail e do healthcheck kind.
function tab(tab_name: string): ()
    ctx.tab = tab_name
    -- A lista "Execuções anteriores" da aba Logs nasce quando a aba abre.
    if tab_name == "logs" then
        Services.load_log_executions()
    elseif tab_name == "dados" then
        Services.data_load()
    end
end

-- Órfão desde que a aba virou <tabbar>: a barra grava
-- `service_form_healthcheck_kind` sozinha. function hckind(k: string): ()
--     ctx.service_form_healthcheck_kind = k
-- end

return M
