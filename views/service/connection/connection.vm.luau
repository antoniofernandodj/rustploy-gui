--!strict
-- connection.vm.luau — os botões da tela; a lógica está nos handlers.

local function copy(): any
    return require("../../scripts/handlers/services/detail/copy")
end

local function shared_database(): any
    return require("../../scripts/handlers/services/detail/shared_database")
end

return {
    state = {},
    commands = {
        copy_ctx = function(_vm, arg: any)
            copy().copy_ctx(arg)
        end,
        shared_enable = function(_vm)
            shared_database().shared_enable()
        end,
        shared_disable = function(_vm)
            shared_database().shared_disable()
        end,
    },
}
