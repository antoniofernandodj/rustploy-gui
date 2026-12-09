--!strict
-- ingress.vm.luau — os botões de rotas do ingress; a lógica está nos handlers.

local function routes(): any
    return require("../../scripts/handlers/platform/routes")
end

local function nav(): any
    return require("../../scripts/handlers/shell/nav")
end

return {
    state = {},
    commands = {
        ingress_tab = function(_vm, arg: any)
            nav().ingress_tab(arg)
        end,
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
