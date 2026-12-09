--!strict
-- project_services.vm.luau — os botões da tela; a lógica está nos handlers.

local function projects(): any
    return require("../../scripts/handlers/projects/projects")
end

local function lifecycle(): any
    return require("../../scripts/handlers/services/detail/lifecycle")
end

local function wizard(): any
    return require("../../scripts/handlers/services/wizard")
end

return {
    state = {},
    commands = {
        project_deploy = function(_vm)
            lifecycle().project_deploy()
        end,
        open_new_service_window = function(_vm)
            wizard().open_new_service_window()
        end,
        open_services_reorder_window = function(_vm)
            projects().open_services_reorder_window()
        end,
        delete_project = function(_vm, arg: any)
            projects().delete_project(arg)
        end,
    },
}
