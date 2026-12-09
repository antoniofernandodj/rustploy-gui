--!strict
-- dados.vm.luau — os botões da tela; a lógica está nos handlers.

local H = {}

local function data(): any
    return require("../../scripts/handlers/services/detail/data")
end

local function mounted_volumes(): any
    return require("../../scripts/handlers/services/detail/mounted_volumes")
end

local Mod = require("../../scripts/handlers/services/service_backup")
local State = require("../../scripts/infra/state")

function H.service_backup_refresh(): ()
    Mod.load(false)
end

function H.service_backup_now(): ()
    local api = State.api
    local service_id = ctx.selected_service or ""
    if not api or service_id == "" then
        return
    end
    local ok, response =
        api:rpc_checked { ServiceBackupNow = { service_id = service_id } }
    if ok then
        toast {
            message = tostring(i18n.tr("backup iniciado")),
            kind = "success",
        }
        Mod.load()
    else
        toast { message = tostring(response), kind = "error" }
    end
end

function H.service_backup_restore(key: string): ()
    local api = State.api
    local service_id = ctx.selected_service or ""
    if not api or service_id == "" or key == "" then
        return
    end
    local confirmed = confirm {
        title = i18n.tr("Restaurar o backup?"),
        message = i18n.tr(
            "Isto SUBSTITUI os dados atuais do serviço pelo backup escolhido."
        ),
        confirm_label = i18n.tr("Restaurar"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    local ok, response = api:rpc_checked {
        ServiceBackupRestore = {
            service_id = service_id,
            key = key,
            confirm = true,
        },
    }
    if ok then
        toast {
            message = tostring(i18n.tr("restauração iniciada")),
            kind = "success",
        }
        Mod.load()
    else
        toast { message = tostring(response), kind = "error" }
    end
end

function H.service_backup_delete(key: string): ()
    local api = State.api
    local service_id = ctx.selected_service or ""
    if not api or service_id == "" or key == "" then
        return
    end
    local confirmed = confirm {
        title = i18n.tr("Apagar o backup?"),
        message = i18n.tr("Ação irreversível."),
        confirm_label = i18n.tr("Apagar"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    local ok, response = api:rpc_checked {
        ServiceBackupDelete = { service_id = service_id, key = key },
    }
    if ok then
        toast {
            message = tostring(i18n.tr("backup apagado")),
            kind = "success",
        }
        Mod.load()
    else
        toast { message = tostring(response), kind = "error" }
    end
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
            H.service_backup_refresh()
        end,
        service_backup_now = function(_vm)
            H.service_backup_now()
        end,
        service_backup_restore = function(_vm, arg: any)
            H.service_backup_restore(arg)
        end,
        service_backup_delete = function(_vm, arg: any)
            H.service_backup_delete(arg)
        end,
    },
}
