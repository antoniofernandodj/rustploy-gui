--!strict
local Stores = require("../../../scripts/infra/screen_stores")
local State = require("../../../scripts/infra/state")
local Helpers = require("../../../scripts/support/helpers")

local H = {}

-- Settings → Web Server → Salvar. Campo vazio apaga o valor no daemon (desliga
-- o ACME ou tira a rota do registry): limpar um valor gravado pede
-- confirmação, e sem a leitura inicial nada é enviado.
function H.save(
    vm: HomeSettingsWebFormVm,
    typed_email: string,
    typed_registry_domain: string
): ()
    local api = State.api
    local saved = State.saved_daemon_settings
    if not api then
        return
    end
    if not saved then
        toast {
            message = i18n.tr(
                "As configurações do servidor não foram lidas. Reconecte "
                    .. "antes de salvar."
            ),
            kind = "error",
        }
        return
    end
    local email = Helpers.trim(typed_email)
    local registry_domain = Helpers.trim(typed_registry_domain)
    if
        (email == "" and saved.email ~= "")
        or (registry_domain == "" and saved.registry_domain ~= "")
    then
        local confirmed = confirm {
            title = i18n.tr("Apagar configuração do servidor?"),
            message = i18n.tr(
                "Um campo vazio apaga o valor gravado: sem e-mail, o servidor "
                    .. "para de emitir certificados; sem domínio, o registry "
                    .. "deixa de ser publicado."
            ),
            confirm_label = i18n.tr("Apagar e salvar"),
            destructive = true,
        }
        if not confirmed then
            return
        end
    end
    vm.message = i18n.tr("salvando…")
    local set_ok, set_response = api:rpc_checked {
        SetDaemonSettings = {
            acme_email = if email ~= "" then email else nil,
            registry_domain = if registry_domain ~= ""
                then registry_domain
                else nil,
        },
    }
    vm.message = ""
    if set_ok then
        State.saved_daemon_settings =
            { email = email, registry_domain = registry_domain }
        Stores.web.set("server_settings_email", email)
        Stores.web.set("server_settings_registry_domain", registry_domain)
    end
    toast {
        message = if set_ok
            then i18n.tr("configurações salvas")
            else tostring(set_response),
        kind = if set_ok then "success" else "error",
    }
end

return {
    state = { email = "", registry_domain = "", message = "" },
    reset_on = { "saved_email", "saved_registry_domain" },
    init = function(vm: HomeSettingsWebFormVm)
        vm.email = tostring(vm.props.saved_email or "")
        vm.registry_domain = tostring(vm.props.saved_registry_domain or "")
    end,
    commands = {
        save = function(vm: HomeSettingsWebFormVm)
            H.save(vm, vm.email, vm.registry_domain)
        end,
    },
}
