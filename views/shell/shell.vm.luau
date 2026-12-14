--!strict
-- shell.vm.luau — os botões da tela; a lógica está nos handlers.

local Stores = require("../scripts/infra/screen_stores")
local H = {}

local function nav()
    return require("../scripts/handlers/shell/nav")
end

local State = require("../scripts/infra/state")

function H.stop_all(): ()
    local confirmed = confirm {
        title = i18n.tr("Parar todos os serviços?"),
        message = i18n.tr(
            "Todos os serviços em execução serão parados agora. Você pode "
                .. "reiniciá-los depois com um novo deploy."
        ),
        confirm_label = i18n.tr("Parar todos"),
        destructive = true,
    }

    if not confirmed then
        return
    end

    local api = State.api
    if not api then
        return
    end
    Stores.login.set { status_line = i18n.tr("parando todos…") }
    local stop_all_managed_ok, stop_all_managed_response =
        api:rpc_checked("StopAllManaged")
    if stop_all_managed_ok then
        local stopped_count = stop_all_managed_response.StopAllResult
                and stop_all_managed_response.StopAllResult.count
            or 0
        Stores.login.set { status_line = "parados: " .. tostring(stopped_count) }
    else
        Stores.login.set { status_line = "erro: " .. stop_all_managed_response }
    end
end

local Mod = require("../scripts/handlers/shell/nav")
local Settings = require("../scripts/handlers/settings/settings")

local function open_view(view: string): ()
    Mod.open_view(view)
end

-- Botão "Abrir" do aviso do topo da sincronização com o git.
function H.state_git_open(): ()
    Mod.goto_view("settings")
    Stores.settings.set { settings_tab = "gitsync" }
    Settings.git_provider_refresh_list()
end

return {
    store = Stores.of(
        Stores.service_shared,
        Stores.shell,
        Stores.updates_shared_2,
        Stores.projects_shared,
        Stores.api,
        Stores.state_git_alert,
        Stores.navigation
    ),
    state = {},
    commands = {
        nav_deployments = function(_vm: ShellVm)
            open_view("deployments")
        end,
        nav_deploy_engine = function(_vm: ShellVm)
            open_view("deploy_engine")
        end,
        nav_running = function(_vm: ShellVm)
            open_view("running")
        end,
        nav_monitoring = function(_vm: ShellVm)
            open_view("monitoring")
        end,
        nav_schedules = function(_vm: ShellVm)
            open_view("schedules")
        end,
        nav_ingress = function(_vm: ShellVm)
            open_view("ingress")
        end,
        nav_explorer = function(_vm: ShellVm)
            open_view("explorer")
        end,
        nav_volumes = function(_vm: ShellVm)
            open_view("volumes")
        end,
        nav_infra = function(_vm: ShellVm)
            nav().nav_infra()
        end,
        nav_runtime = function(_vm: ShellVm)
            open_view("runtime")
        end,
        nav_projects = function(_vm: ShellVm)
            nav().nav_projects()
        end,
        nav_settings = function(_vm: ShellVm)
            open_view("settings")
        end,
        state_git_open = function(_vm: ShellVm)
            H.state_git_open()
        end,
        nav_support = function(_vm: ShellVm)
            open_view("support")
        end,
        stop_all = function(_vm: ShellVm)
            H.stop_all()
        end,
        disconnect = function(_vm: ShellVm)
            require("../scripts/handlers/shell/connection").disconnect()
        end,
    },
}
