--!strict
-- web.vm.luau — os botões da tela; a lógica está nos handlers.

local function copy(): any
    return require("../../../scripts/handlers/services/detail/copy")
end

return {
    state = {},
    commands = {
        copy_ctx = function(_vm, arg: any)
            copy().copy_ctx(arg)
        end,
    },
}
