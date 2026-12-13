--!strict
-- deployments.vm.luau — os botões da tela; a lógica está nos handlers.

local Screens = require("../../scripts/infra/screen_stores")
local function stream(): any
    return require("../../scripts/handlers/shell/stream")
end

return {
    store = {
        Screens.deployments_2,
        Screens.executando_shared,
        Screens.service_shared_2,
        Screens.table_sort,
    },
    state = {},
    commands = {
        deployments_clear_finished = function(_vm)
            stream().deployments_clear_finished()
        end,
    },
}
