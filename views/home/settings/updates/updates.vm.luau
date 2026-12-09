--!strict
-- updates.vm.luau — os botões da tela; a lógica está nos handlers.

local function settings(): any
    return require("../../../scripts/handlers/settings/settings")
end

local function copy(): any
    return require("../../../scripts/handlers/services/detail/copy")
end

return {
    state = {},
    commands = {
        copy_ctx = function(_vm, arg: any)
            copy().copy_ctx(arg)
        end,
        update_check_now = function(_vm)
            settings().update_check_now()
        end,
        update_app_cancel = function(_vm)
            settings().update_app_cancel()
        end,
        update_app_apply = function(_vm)
            settings().update_app_apply()
        end,
        update_apply = function(_vm)
            settings().update_apply()
        end,
        update_rollback = function(_vm)
            settings().update_rollback()
        end,
    },
}
