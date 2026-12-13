--!strict
-- deploy_engine.vm.luau — os botões da tela; a lógica está nos handlers.

local Screens = require("../../scripts/infra/screen_stores")
local H = {}

function H.deploy_engine_tab(tab_name: string): ()
    Screens.deploy_engine.deploy_engine_tab = tab_name
end

return {
    store = {
        Screens.deploy_engine_shared,
        Screens.deploy_engine_shared_2,
        Screens.deploy_engine,
        Screens.deploy_engine_shared_3,
    },
    state = {},
    commands = {
        deploy_engine_tab = function(_vm, arg: any)
            H.deploy_engine_tab(arg)
        end,
    },
}
