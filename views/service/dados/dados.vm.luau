--!strict
-- dados.vm.luau — os botões da tela; a lógica está nos handlers.

local function data(): any
    return require("../../scripts/handlers/services/detail/data")
end

local function mounted_volumes(): any
    return require("../../scripts/handlers/services/detail/mounted_volumes")
end

local function service_backup(): any
    return require("../../scripts/handlers/services/service_backup")
end

return {
    state = {},
    commands = {
        data_pick_file = function(_vm)
            data().data_pick_file()
        end,
        data_preview = function(_vm)
            data().data_preview()
        end,
        data_confirm = function(_vm)
            data().data_confirm()
        end,
        service_volume_detach = function(_vm, arg: any)
            mounted_volumes().service_volume_detach(arg)
        end,
        service_backup_refresh = function(_vm)
            service_backup().service_backup_refresh()
        end,
        service_backup_now = function(_vm)
            service_backup().service_backup_now()
        end,
        service_backup_restore = function(_vm, arg: any)
            service_backup().service_backup_restore(arg)
        end,
        service_backup_delete = function(_vm, arg: any)
            service_backup().service_backup_delete(arg)
        end,
    },
}
