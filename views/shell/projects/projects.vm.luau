--!strict
-- projects.vm.luau — os botões da tela; a lógica está nos handlers.

local function projects(): any
    return require("../../scripts/handlers/projects/projects")
end

return {
    state = {},
    commands = {
        open_new_project_window = function(_vm)
            projects().open_new_project_window()
        end,
    },
}
