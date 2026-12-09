--!strict
-- project_services.vm.luau — os botões da tela; a lógica está nos handlers.

local function projects(): any
    return require("../../scripts/handlers/projects/projects")
end

return {
    state = {},
    commands = {
        open_services_reorder_window = function(_vm)
            projects().open_services_reorder_window()
        end,
        delete_project = function(_vm, arg: any)
            projects().delete_project(arg)
        end,
    },
}
