--!strict
-- monitoring.vm.luau — a tela só lê o que o app publica no(s) store(s).

local Stores = require("../../scripts/infra/screen_stores")

return {
    store = Stores.of(
        Stores.executando_shared,
        Stores.monitoring,
        Stores.table_sort
    ),
}
