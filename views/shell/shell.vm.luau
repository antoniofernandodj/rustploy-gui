--!strict
-- shell.vm.luau — os botões da tela; a lógica está nos handlers.

local function projects(): any
    return require("../scripts/handlers/projects/projects")
end

local function nav(): any
    return require("../scripts/handlers/shell/nav")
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
            projects().stop_all()
        end,
    },
}
