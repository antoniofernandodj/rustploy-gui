--!strict
-- historico.vm.luau — a tela só lê o que o app publica no(s) store(s).

local Screens = require("../../../scripts/infra/screen_stores")

return {
    store = {
        Screens.deploy_engine_shared_2,
        Screens.historico,
        Screens.table_sort,
    },
}
