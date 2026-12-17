--!strict
-- updates.vm.luau — os botões da tela; a lógica está nos handlers.

local Stores = require("../../../scripts/infra/screen_stores")
local function settings()
    return require("../../../scripts/handlers/settings/settings")
end

local function copy()
    return require("../../../scripts/handlers/services/detail/copy")
end

local Mod = require("../../../scripts/handlers/settings/settings")
local State = require("../../../scripts/infra/state")

local H = {}

function H.update_check_now(): ()
    Mod.update_check(true)
    Mod.update_app_check()
end

-- Atualiza o daemon pelo app (Command::ApplyUpdate). A confirmação diz o que
-- vai acontecer; se há deploy em andamento o daemon recusa e a pessoa decide
-- de novo.
function H.update_apply(): ()
    local api = State.api
    if not api then
        return
    end
    local confirmed = confirm {
        title = i18n.tr("Atualizar o daemon?"),
        message = i18n.tr("O daemon baixa a versão ")
            .. Stores.updates.update_latest_version
            .. i18n.tr(
                ", confere a assinatura e a instala. Ele reinicia (os "
                    .. "containers dos serviços continuam rodando) e esta "
                    .. "janela volta ao login. Um snapshot do banco é "
                    .. "guardado antes."
            ),
        confirm_label = i18n.tr("Atualizar"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    Stores.updates.set {
        update_progress_message = i18n.tr("pedindo a atualização…"),
    }
    local apply_ok, apply_response =
        api:rpc_checked { ApplyUpdate = { allow_active_deploys = false } }
    if
        not apply_ok
        and string.find(tostring(apply_response), "DeploysInProgress", 1, true)
    then
        local confirmed_anyway = confirm {
            title = i18n.tr("Há deploy em andamento"),
            message = i18n.tr(
                "Atualizar agora interrompe o deploy que está rodando ou na "
                    .. "fila. Atualizar mesmo assim?"
            ),
            confirm_label = i18n.tr("Atualizar mesmo assim"),
            destructive = true,
        }
        if not confirmed_anyway then
            Stores.updates.set { update_progress_message = "" }
            return
        end
        apply_ok, apply_response =
            api:rpc_checked { ApplyUpdate = { allow_active_deploys = true } }
    end
    if not apply_ok then
        Stores.updates.set {
            update_progress_message = tostring(apply_response),
        }
        toast { message = tostring(apply_response), kind = "error" }
        return
    end
    Stores.updates.set {
        update_progress_message = i18n.tr(
            "Atualizando… o daemon vai reiniciar e esta janela volta ao "
                .. "login. Entre de novo em cerca de um minuto."
        ),
    }
    State.restart_notice = i18n.tr("Atualizando o daemon para a ")
        .. Stores.updates.update_latest_version
        .. i18n.tr(
            ": ele reiniciou e você voltou ao login. Entre de novo em cerca "
                .. "de um minuto."
        )
    toast { message = i18n.tr("Atualização iniciada"), kind = "success" }
end

-- Volta os binários para os do backup da última atualização
-- (Command::UpdateRollback).
function H.update_rollback(): ()
    local api = State.api
    if not api then
        return
    end
    local confirmed = confirm {
        title = i18n.tr("Reverter para a versão anterior?"),
        message = i18n.tr(
            "Restaura os binários do backup da última atualização e reinicia "
                .. "o daemon. O banco não é revertido: se a versão nova "
                .. "migrou o esquema, o snapshot guardado antes da "
                .. "atualização fica no diretório do banco."
        ),
        confirm_label = i18n.tr("Reverter"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    Stores.updates.set { update_progress_message = i18n.tr("revertendo…") }
    local rollback_ok, rollback_response = api:rpc_checked("UpdateRollback")
    if not rollback_ok then
        Stores.updates.set {
            update_progress_message = tostring(rollback_response),
        }
        toast { message = tostring(rollback_response), kind = "error" }
        return
    end
    Stores.updates.set {
        update_progress_message = i18n.tr(
            "Revertendo… o daemon vai reiniciar e esta janela volta ao login. "
                .. "Entre de novo em cerca de um minuto."
        ),
    }
    State.restart_notice = i18n.tr(
        "Revertendo o daemon para a versão anterior: ele reiniciou e você "
            .. "voltou ao login. Entre de novo em cerca de um minuto."
    )
    toast { message = i18n.tr("Reversão iniciada"), kind = "success" }
end

return {
    store = Stores.of(
        Stores.updates,
        Stores.updates_shared,
        Stores.updates_shared_2
    ),
    state = {},
    commands = {
        copy_value = function(_vm: HomeSettingsUpdatesVm, value: string)
            copy().copy_value(value)
        end,
        update_check_now = function(_vm: HomeSettingsUpdatesVm)
            H.update_check_now()
        end,
        update_app_cancel = function(_vm: HomeSettingsUpdatesVm)
            settings().update_app_cancel()
        end,
        update_app_apply = function(_vm: HomeSettingsUpdatesVm)
            settings().update_app_apply()
        end,
        update_apply = function(_vm: HomeSettingsUpdatesVm)
            H.update_apply()
        end,
        update_rollback = function(_vm: HomeSettingsUpdatesVm)
            H.update_rollback()
        end,
    },
}
