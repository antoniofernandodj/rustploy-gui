--!strict
-- service.vm.luau — os botões da tela; a lógica está nos handlers.

local function projects(): any
    return require("../scripts/handlers/projects/projects")
end

local function bundle(): any
    return require("../scripts/handlers/services/bundle")
end

local function execution_logs(): any
    return require("../scripts/handlers/services/detail/execution_logs")
end

local function lifecycle(): any
    return require("../scripts/handlers/services/detail/lifecycle")
end

local function nav(): any
    return require("../scripts/handlers/shell/nav")
end

return {
    state = {},
    commands = {
        nav_infra = function(_vm)
            nav().nav_infra()
        end,
        open_export_window = function(_vm)
            bundle().open_export_window()
        end,
        open_logs_window = function(_vm)
            execution_logs().open_logs_window()
        end,
        service_deploy = function(_vm)
            lifecycle().service_deploy()
        end,
        service_rebuild = function(_vm)
            lifecycle().service_rebuild()
        end,
        service_reload = function(_vm)
            lifecycle().service_reload()
        end,
        service_stop = function(_vm)
            lifecycle().service_stop()
        end,
        service_warm = function(_vm)
            lifecycle().service_warm()
        end,
        open_project = function(_vm, arg: any)
            projects().open_project(arg)
        end,
    },
}
