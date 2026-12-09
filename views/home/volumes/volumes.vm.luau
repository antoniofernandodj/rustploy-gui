--!strict
-- volumes.vm.luau — os botões da tela; a lógica está nos handlers.

local function volumes(): any
    return require("../../scripts/handlers/services/volumes")
end

return {
    state = {},
    commands = {
        volumes_refresh = function(_vm)
            volumes().volumes_refresh()
        end,
        volumes_adopt = function(_vm, arg: any)
            volumes().volumes_adopt(arg)
        end,
        volumes_remove = function(_vm, arg: any)
            volumes().volumes_remove(arg)
        end,
    },
}
