--!strict
-- containers.vm.luau — os botões de containers; a lógica está nos handlers.

local function runtime(): any
    return require("../../../scripts/handlers/platform/runtime")
end

return {
    state = {},
    commands = {
        runtime_prune_containers = function(_vm)
            runtime().prune_containers()
        end,
        runtime_remove_container = function(_vm, arg: any)
            runtime().remove_container(arg)
        end,
        runtime_stop_container = function(_vm, arg: any)
            runtime().stop_container(arg)
        end,
    },
}
