--!strict
-- deploy_engine.vm.luau — os botões da tela; a lógica está nos handlers.

local function nav(): any
    return require("../../scripts/handlers/shell/nav")
end

return {
    state = {},
    commands = {
        deploy_engine_tab = function(_vm, arg: any)
            nav().deploy_engine_tab(arg)
        end,
    },
}
