--!strict
-- shell.vm.luau — os botões da tela; a lógica está nos handlers.

local H = {}

local function nav(): any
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
    ctx.status_line = i18n.tr("parando todos…")
    local stop_all_managed_ok, stop_all_managed_response =
        api:rpc_checked("StopAllManaged")
    if stop_all_managed_ok then
        local stopped_count = stop_all_managed_response.StopAllResult
                and stop_all_managed_response.StopAllResult.count
            or 0
        ctx.status_line = "parados: " .. tostring(stopped_count)
    else
        ctx.status_line = "erro: " .. stop_all_managed_response
    end
end

return {
    state = {},
    commands = {
        nav_deployments = function(_vm)
            nav().nav_deployments()
        end,
        nav_deploy_engine = function(_vm)
            nav().nav_deploy_engine()
        end,
        nav_running = function(_vm)
            nav().nav_running()
        end,
        nav_monitoring = function(_vm)
            nav().nav_monitoring()
        end,
        nav_schedules = function(_vm)
            nav().nav_schedules()
        end,
        nav_ingress = function(_vm)
            nav().nav_ingress()
            -- As rotas próprias não vêm no snapshot: busca ao entrar na tela.
            local state = require("../scripts/infra/state")
            if state.api then
                require("../scripts/domain/routes_store").publish_list(ctx, state.api, state.snap)
            end
        end,
        nav_volumes = function(_vm)
            nav().nav_volumes()
        end,
        nav_infra = function(_vm)
            nav().nav_infra()
        end,
        nav_runtime = function(_vm)
            nav().nav_runtime()
        end,
        nav_projects = function(_vm)
            nav().nav_projects()
        end,
        nav_settings = function(_vm)
            nav().nav_settings()
        end,
        state_git_open = function(_vm)
            nav().state_git_open()
        end,
        nav_support = function(_vm)
            nav().nav_support()
        end,
        stop_all = function(_vm)
            H.stop_all()
        end,
    },
}
