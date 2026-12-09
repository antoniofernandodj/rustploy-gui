--!strict
-- images.vm.luau — os botões de imagens; a lógica está nos handlers.

local function runtime(): any
    return require("../../../scripts/handlers/platform/runtime")
end

return {
    state = {},
    commands = {
        runtime_remove_image = function(_vm, arg: any)
            runtime().remove_image(arg)
        end,
    },
}
