--!strict
--!nolint FunctionUnused
-- handlers/nav.luau — navegação da sidebar/tabs e busca do topbar.

local State = require("../state")
local Stream = require("stream")
local Registry = require("registry")
local History = require("history")
local Settings = require("settings")
local DataBackup = require("data_backup")
local Recover = require("recover")
local RecoveryKey = require("recovery_key")
local Services = require("services")
local Environments = require("environments")
local ProjectDatabases = require("project_databases")
local Routes = require("routes")
local Volumes = require("volumes")

local function goto_view(view: string): ()
    if (ctx.view or "") ~= view or (ctx.selected_service or "") ~= "" then
        History.push()
    end
    ctx.view = view
    ctx.selected_service = ""
end

function nav_deployments(): ()
    goto_view("deployments")
end

function nav_deploy_engine(): ()
    goto_view("deploy_engine")
    if (ctx.deploy_engine_tab or "") == "" then
        ctx.deploy_engine_tab = "fila"
    end
end

function nav_running(): ()
    goto_view("running")
end

function nav_monitoring(): ()
    goto_view("monitoring")
end

function nav_schedules(): ()
    goto_view("schedules")
end

function nav_ingress(): ()
    goto_view("ingress")
    if (ctx.ingress_tab or "") == "" then
        ctx.ingress_tab = "domains"
    end
    Routes.load()
end

function nav_volumes(): ()
    goto_view("volumes")
    Volumes.load()
end

function nav_docker(): ()
    goto_view("docker")
end

function nav_projects(): ()
    goto_view("projects")
    ctx.selected_project_id = ""
end

function nav_settings(): ()
    goto_view("settings")
    ctx.settings_tab = "web"
    -- Defaults do form de conexão Git (destaca a aba certa e o método OAuth).
    if (ctx.git_provider_kind or "") == "" then
        ctx.git_provider_kind = "gitea"
    end
    if (ctx.git_provider_mode or "") == "" then
        ctx.git_provider_mode = "oauth"
    end
    -- Mesma ação do botão "Refresh git list": a aba Sync precisa da lista já
    -- carregada.
    Settings.git_provider_refresh_list()
    DataBackup.load()
    Recover.load()
    RecoveryKey.load()
end

-- Botão "Abrir" do aviso do topo da sincronização com o git.
function state_git_open(): ()
    goto_view("settings")
    ctx.settings_tab = "gitsync"
    Settings.git_provider_refresh_list()
end

function nav_support(): ()
    goto_view("support")
end

-- Voltar uma visão: Backspace, Alt+← e o botão "voltar" do mouse (o motor
-- chama `on_back` quando a pilha de telas dele está vazia, que é sempre o caso
-- aqui).
function on_back(): ()
    History.back()
end

-- Genérico p/ NavItem que usa action="nav" com value=target (se algum usar).
function nav(view: string?): ()
    if view then
        goto_view(view)
    end
end

-- Abas (TabButton dispara `project_tab:services`, `docker_tab:images`, …).
function project_tab(tab_name: string): ()
    ctx.project_tab = tab_name
    if tab_name == "environments" then
        Environments.load()
    elseif tab_name == "databases" then
        ProjectDatabases.load()
    end
end

function docker_tab(tab_name: string): ()
    ctx.docker_tab = tab_name
    if tab_name == "registry" then
        Registry.refresh_tokens()
    end
end

-- Abas da tela Ingress: domains, ports, custom.
function ingress_tab(tab_name: string): ()
    ctx.ingress_tab = tab_name
end

function deploy_engine_tab(tab_name: string): ()
    ctx.deploy_engine_tab = tab_name
end

function deploy_tab(tab_name: string): ()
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

function select_provider_tab(tab_name: string): ()
    ctx.provider_tab = tab_name
end

-- Órfão desde que a aba virou <tabbar>: a barra grava
-- `service_form_healthcheck_kind` sozinha. function hckind(k: string): ()
--     ctx.service_form_healthcheck_kind = k
-- end

-- Setter genérico de campo (on_change="field:<chave>").
function field(key: string?, value: string?): ()
    if key then
        ctx[key] = value or ""
    end
end

function search_changed(search_text: string): ()
    ctx.search = search_text or ""
    State.search_term = string.lower(search_text or "")
    Stream.rebuild_lists()
    Stream.update_open_project()
end
