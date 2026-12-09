--!strict
-- table_link.vm.luau — os botões da tela; a lógica está nos handlers.

local function projects(): any
    return require("../../scripts/handlers/projects/projects")
end

local function detail(): any
    return require("../../scripts/handlers/services/detail/detail")
end

return {
    state = {},
    commands = {
        open_service = function(_vm, arg: any)
            detail().open_service(arg)
        end,
        open_project = function(_vm, arg: any)
            projects().open_project(arg)
        end,
    },
}
