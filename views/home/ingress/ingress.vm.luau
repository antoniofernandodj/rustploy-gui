--!strict
-- ingress.vm.luau — os botões de rotas do ingress; a lógica está nos handlers.

local function routes(): any
    return require("../../scripts/handlers/platform/routes")
end

return {
    state = {},
    commands = {
        route_new = function(_vm)
            routes().new()
        end,
        route_edit = function(_vm, arg: any)
            routes().edit(arg)
        end,
        route_delete = function(_vm, arg: any)
            routes().delete(arg)
        end,
    },
}
