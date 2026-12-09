--!strict
--!nolint FunctionUnused
-- handlers/shell/nav.luau — navegação da sidebar/tabs.

local Registry = require("../platform/registry")
local History = require("history")
local Settings = require("../settings/settings")
local Recover = require("../settings/recover")
local RecoveryKey = require("../settings/recovery_key")
local Services = require("../services/services")
local Environments = require("../projects/environments")
local ProjectDatabases = require("../projects/project_databases")
local Routes = require("../platform/routes")
local Volumes = require("../services/volumes")
local Infra = require("../platform/infra")

local M = {}

local function goto_view(view: string): ()
    if (ctx.view or "") ~= view or (ctx.selected_service or "") ~= "" then
        History.push()
    end
    ctx.view = view
    ctx.selected_service = ""
end

function M.nav_deployments(): ()
    goto_view("deployments")
end

function M.nav_deploy_engine(): ()
    goto_view("deploy_engine")
    if (ctx.deploy_engine_tab or "") == "" then
        ctx.deploy_engine_tab = "fila"
    end
end

function M.nav_running(): ()
    goto_view("running")
end

function M.nav_monitoring(): ()
    goto_view("monitoring")
end

function M.nav_schedules(): ()
    goto_view("schedules")
end

function M.nav_ingress(): ()
    goto_view("ingress")
    if (ctx.ingress_tab or "") == "" then
        ctx.ingress_tab = "domains"
    end
    Routes.load()
end

function M.nav_volumes(): ()
    goto_view("volumes")
    Volumes.load()
end

function M.nav_infra(): ()
    goto_view("infra")
    Infra.load()
end

function M.nav_runtime(): ()
    goto_view("runtime")
end

function M.nav_projects(): ()
    goto_view("projects")
    ctx.selected_project_id = ""
end

function M.nav_settings(): ()
    goto_view("settings")
    ctx.settings_tab = "web"
    -- Mesma ação do botão "Refresh git list": a aba Sync precisa da lista já
    -- carregada.
    Settings.git_provider_refresh_list()
    Recover.load()
    RecoveryKey.load()
end

-- Botão "Abrir" do aviso do topo da sincronização com o git.
function M.state_git_open(): ()
    goto_view("settings")
    ctx.settings_tab = "gitsync"
    Settings.git_provider_refresh_list()
end

function M.nav_support(): ()
    goto_view("support")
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
        goto_view(view)
    end
end

-- Abas (TabButton dispara `project_tab:services`, `runtime_tab:images`, …).
function M.project_tab(tab_name: string): ()
    ctx.project_tab = tab_name
    if tab_name == "environments" then
        Environments.load()
    elseif tab_name == "databases" then
        ProjectDatabases.load()
    end
end

function M.runtime_tab(tab_name: string): ()
    ctx.runtime_tab = tab_name
    if tab_name == "registry" then
        Registry.refresh_tokens()
    end
end

-- Abas da tela Ingress: domains, ports, custom.
function M.ingress_tab(tab_name: string): ()
    ctx.ingress_tab = tab_name
end

function M.deploy_engine_tab(tab_name: string): ()
    ctx.deploy_engine_tab = tab_name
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

function M.select_provider_tab(tab_name: string): ()
    ctx.provider_tab = tab_name
end

-- Órfão desde que a aba virou <tabbar>: a barra grava
-- `service_form_healthcheck_kind` sozinha. function hckind(k: string): ()
--     ctx.service_form_healthcheck_kind = k
-- end

return M
