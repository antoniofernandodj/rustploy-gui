--!strict
-- advanced.vm.luau — os botões da tela; a lógica está nos handlers.

local function links(): any
    return require("../../scripts/handlers/services/detail/links")
end

return {
    state = {},
    commands = {
        consumer_delete = function(_vm, arg: any)
            links().consumer_delete(arg)
        end,
        dependency_delete = function(_vm, arg: any)
            links().dependency_delete(arg)
        end,
    },
}
