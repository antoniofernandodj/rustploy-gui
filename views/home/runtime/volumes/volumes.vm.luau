--!strict
-- volumes.vm.luau — os botões de volumes; a lógica está nos handlers.

local function runtime(): any
    return require("../../../scripts/handlers/platform/runtime")
end

return {
    state = {},
    commands = {
        runtime_remove_volume = function(_vm, arg: any)
            runtime().remove_volume(arg)
        end,
    },
}
