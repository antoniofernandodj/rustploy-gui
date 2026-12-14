--!strict
-- deployments.vm.luau — os botões da tela; a lógica está nos handlers.

local Stores = require("../../scripts/infra/screen_stores")
local function stream()
    return require("../../scripts/handlers/shell/stream")
end

return {
    store = Stores.of(
        Stores.deployments_2,
        Stores.executando_shared,
        Stores.service_shared_2,
        Stores.table_sort
    ),
    state = {},
    commands = {
        deployments_clear_finished = function(_vm: ShellDeploymentsVm)
            stream().deployments_clear_finished()
        end,
    },
}
