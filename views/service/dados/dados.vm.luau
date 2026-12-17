--!strict
-- dados.vm.luau — os botões da tela; a lógica está nos handlers.

local Stores = require("../../scripts/infra/screen_stores")
local H = {}

local function mounted_volumes()
    return require("../../scripts/handlers/services/detail/mounted_volumes")
end

local Mod = require("../../scripts/handlers/services/service_backup")
local State = require("../../scripts/infra/state")

function H.service_backup_refresh(): ()
    Mod.load(false)
end

function H.service_backup_now(): ()
    local api = State.api
    local service_id = Stores.selection_service.selected_service or ""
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
    local service_id = Stores.selection_service.selected_service or ""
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
    local service_id = Stores.selection_service.selected_service or ""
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

function H.data_pick_file(): ()
    local path = open_file {
        title = i18n.tr("Escolher pacote de dados"),
        filters = {
            { name = "Rustploy data", extensions = { "rpdata", "age" } },
        },
    }
    if not path then
        return
    end
    State.session.data_file_path = path
    Stores.dados.set("data_file_name", path:match("([^/\\]+)$") or path)
    Stores.dados.set {
        data_preview_text = "",
        data_result_text = "",
        data_message = "",
    }
end

--- 1º passo: o daemon confere o pacote e diz o que seria substituído (nada
--- muda).
function H.data_preview(): ()
    local api = State.api
    local service_id = Stores.selection_service.selected_service or ""
    local path = State.session.data_file_path or ""
    if not api or service_id == "" then
        return
    end
    if path == "" then
        Stores.dados.set {
            data_message = i18n.tr("escolha um pacote primeiro"),
        }
        return
    end
    Stores.dados.set { data_message = i18n.tr("conferindo…") }
    local ok, report = api:upload_service_data(service_id, path, false)
    if not ok then
        Stores.dados.set {
            data_message = i18n.tr("erro: ") .. tostring(report),
        }
        toast { message = tostring(report), kind = "error" }
        return
    end
    Stores.dados.set {
        data_message = "",
        data_preview_text = table.concat(report.parts or {}, "\n"),
    }
end

--- 2º passo: confirmado, envia de novo e aplica.
function H.data_confirm(): ()
    local api = State.api
    local service_id = Stores.selection_service.selected_service or ""
    local path = State.session.data_file_path or ""
    if not api or service_id == "" or path == "" then
        return
    end
    local confirmed = confirm {
        title = i18n.tr("Substituir os dados?"),
        message = i18n.tr(
            "Isto SUBSTITUI os dados atuais do serviço. Clique de novo para "
                .. "confirmar."
        ),
        confirm_label = i18n.tr("Substituir"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    Stores.dados.set { data_message = i18n.tr("importando…") }
    local ok, report = api:upload_service_data(service_id, path, true)
    if not ok then
        Stores.dados.set {
            data_message = i18n.tr("erro: ") .. tostring(report),
        }
        toast { message = tostring(report), kind = "error" }
        return
    end
    Stores.dados.set {
        data_message = "",
        data_preview_text = "",
        data_result_text = table.concat(report.checks or {}, "\n"),
    }
    toast { message = i18n.tr("dados importados"), kind = "success" }
end

return {
    store = Stores.of(Stores.dados, Stores.selection_service),
    state = {},
    commands = {
        data_pick_file = function(_vm: ServiceDadosVm)
            H.data_pick_file()
        end,
        data_preview = function(_vm: ServiceDadosVm)
            H.data_preview()
        end,
        data_confirm = function(_vm: ServiceDadosVm)
            H.data_confirm()
        end,
        service_volume_detach = function(_vm: ServiceDadosVm, arg: string)
            mounted_volumes().service_volume_detach(arg)
        end,
        service_backup_refresh = function(_vm: ServiceDadosVm)
            H.service_backup_refresh()
        end,
        service_backup_now = function(_vm: ServiceDadosVm)
            H.service_backup_now()
        end,
        service_backup_restore = function(_vm: ServiceDadosVm, arg: string)
            H.service_backup_restore(arg)
        end,
        service_backup_delete = function(_vm: ServiceDadosVm, arg: string)
            H.service_backup_delete(arg)
        end,
    },
}
