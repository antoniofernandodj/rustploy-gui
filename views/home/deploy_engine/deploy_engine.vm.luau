--!strict
-- deploy_engine.vm.luau — os botões da tela; a lógica está nos handlers.

local H = {}


function H.deploy_engine_tab(tab_name: string): ()
    ctx.deploy_engine_tab = tab_name
end

return {
    state = {},
    commands = {
        deploy_engine_tab = function(_vm, arg: any)
            H.deploy_engine_tab(arg)
        end,
    },
}
