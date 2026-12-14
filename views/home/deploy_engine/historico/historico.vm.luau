--!strict
-- historico.vm.luau — a tela só lê o que o app publica no(s) store(s).

local Stores = require("../../../scripts/infra/screen_stores")

return {
    store = Stores.of(
        Stores.deploy_engine_shared_2,
        Stores.historico,
        Stores.table_sort
    ),
}
