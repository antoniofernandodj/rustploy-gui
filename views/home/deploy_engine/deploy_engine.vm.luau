--!strict
-- deploy_engine.vm.luau — os botões da tela; a lógica está nos handlers.

local Stores = require("../../scripts/infra/screen_stores")
local H = {}

function H.deploy_engine_tab(tab_name: string): ()
    Stores.deploy_engine.set("deploy_engine_tab", tab_name)
end

return {
    store = Stores.of(
        Stores.deploy_engine_shared,
        Stores.deploy_engine_shared_2,
        Stores.deploy_engine,
        Stores.deploy_engine_shared_3
    ),
    state = {},
    commands = {
        deploy_engine_tab = function(_vm: HomeDeployEngineVm, arg: string)
            H.deploy_engine_tab(arg)
        end,
    },
}
