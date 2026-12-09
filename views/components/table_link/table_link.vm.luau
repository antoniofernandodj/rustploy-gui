--!strict
-- table_link.vm.luau — os botões da tela; a lógica está nos handlers.

local function projects(): any
    return require("../../scripts/handlers/projects/projects")
end

return {
    state = {},
    commands = {
        open_project = function(_vm, arg: any)
            projects().open_project(arg)
        end,
    },
}
