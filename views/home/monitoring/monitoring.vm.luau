--!strict
-- monitoring.vm.luau — a tela só lê o que o app publica no(s) store(s).

local Screens = require("../../scripts/infra/screen_stores")

return {
    store = {
        Screens.executando_shared,
        Screens.monitoring,
        Screens.table_sort,
    },
}
