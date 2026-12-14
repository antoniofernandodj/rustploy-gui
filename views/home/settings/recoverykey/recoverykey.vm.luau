--!strict
-- recoverykey.vm.luau — os botões da tela; a lógica está nos handlers.

local Stores = require("../../../scripts/infra/screen_stores")
local State = require("../../../scripts/infra/state")
local Mod = require("../../../scripts/handlers/settings/recovery_key")

local H = {}

--- "Baixar de novo" (a pessoa moveu/apagou o arquivo antes de guardar).
function H.recovery_key_save_again(): ()
    if Stores.recoverykey.recovery_key_generated ~= true then
        return
    end
    Mod.save_file_now()
end

function H.recovery_key_copy(): ()
    if Stores.recoverykey.recovery_key_generated ~= true then
        return
    end
    copy(Stores.recoverykey.recovery_key_private)
    toast { message = i18n.tr("chave copiada"), kind = "success" }
end

--- "Guardei em lugar seguro": esquece a privada.
function H.recovery_key_dismiss(): ()
    if
        not confirm {
            title = i18n.tr("Fechar a chave de recuperação?"),
            message = i18n.tr(
                "A chave privada não será mostrada de novo. Confirme que você "
                    .. "já a guardou num lugar seguro."
            ),
            confirm_label = i18n.tr("Já guardei, fechar"),
            destructive = true,
        }
    then
        return
    end
    Stores.recoverykey.set {
        recovery_key_generated = false,
        recovery_key_private = "",
    }
    State.session.recovery_key_contents = ""
    Stores.recoverykey.set {
        recovery_key_saved_message = "",
        recovery_key_warning = "",
    }
    Mod.refresh_flags()
end

return {
    store = Stores.of(Stores.recoverykey, Stores.state_git),
    state = {},
    commands = {
        recovery_key_save_again = function(_vm: HomeSettingsRecoverykeyVm)
            H.recovery_key_save_again()
        end,
        recovery_key_copy = function(_vm: HomeSettingsRecoverykeyVm)
            H.recovery_key_copy()
        end,
        recovery_key_dismiss = function(_vm: HomeSettingsRecoverykeyVm)
            H.recovery_key_dismiss()
        end,
    },
}
