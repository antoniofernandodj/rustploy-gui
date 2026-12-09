--!strict
-- databases.vm.luau — os botões da tela; a lógica está nos handlers.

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
        shared_database_edit = function(_vm, arg: any)
            shared_database().shared_database_edit(arg)
        end,
        shared_database_show = function(_vm, arg: any)
            shared_database().shared_database_show(arg)
        end,
        shared_database_delete = function(_vm, arg: any)
            shared_database().shared_database_delete(arg)
        end,
    },
}
