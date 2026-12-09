--!strict
-- networks.vm.luau — os botões de redes; a lógica está nos handlers.

local function runtime(): any
    return require("../../../scripts/handlers/platform/runtime")
end

return {
    state = {},
    commands = {
        runtime_prune_networks = function(_vm)
            runtime().prune_networks()
        end,
        runtime_remove_network = function(_vm, arg: any)
            runtime().remove_network(arg)
        end,
    },
}
