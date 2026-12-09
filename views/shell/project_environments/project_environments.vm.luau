--!strict
-- project_environments.vm.luau — os botões da tela; a lógica está nos handlers.

local function environments(): any
    return require("../../scripts/handlers/projects/environments")
end

return {
    state = {},
    commands = {
        environment_open = function(_vm, arg: any)
            environments().environment_open(arg)
        end,
        environment_open_origin = function(_vm)
            environments().environment_open_origin()
        end,
        environment_refresh = function(_vm)
            environments().environment_refresh()
        end,
        environment_promote_to_origin = function(_vm, arg: any)
            environments().environment_promote_to_origin(arg)
        end,
        environment_bring_from_origin = function(_vm, arg: any)
            environments().environment_bring_from_origin(arg)
        end,
        environment_destroy_here = function(_vm)
            environments().environment_destroy_here()
        end,
        environment_destroy_ask = function(_vm, arg: any)
            environments().environment_destroy_ask(arg)
        end,
    },
}
