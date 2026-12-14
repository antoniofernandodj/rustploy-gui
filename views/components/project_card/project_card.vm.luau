--!strict
-- project_card.vm.luau — os botões da tela; a lógica está nos handlers.

local function projects()
    return require("../../scripts/handlers/projects/projects")
end

return {
    state = {},
    commands = {
        open_project = function(_vm: ComponentsProjectCardVm, arg: string)
            projects().open_project(arg)
        end,
        delete_project = function(_vm: ComponentsProjectCardVm, arg: string)
            projects().delete_project(arg)
        end,
    },
}
