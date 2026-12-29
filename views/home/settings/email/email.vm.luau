--!strict
-- email.vm.luau — Settings → E-mail: o servidor SMTP e o teste automático. A
-- senha nunca volta do daemon; em branco, vale a gravada.

local Protocol = require("../../../scripts/types/protocol")
local Rows = require("../../../scripts/types/rows")
local Helpers = require("../../../scripts/support/helpers")
local Notifications =
    require("../../../scripts/handlers/notifications/notifications")
local Texts = require("../../../scripts/presentation/notifications")

type Vm = HomeSettingsEmailVm

-- A porta de sempre de cada segurança: escolher uma troca a outra.
local PORTS = { starttls = "587", tls = "465", none = "25" }

local H = {}

function H.settings(vm: Vm): Protocol.EmailSettings
    return {
        enabled = vm.is_sending == true,
        host = Helpers.trim(vm.smtp_host),
        port = math.floor(tonumber(vm.smtp_port) or 0),
        security = (vm.smtp_security :: unknown) :: Protocol.EmailSecurity,
        username = Helpers.trim(vm.smtp_username),
        password = if vm.smtp_password == "" then nil else vm.smtp_password,
        from_address = Helpers.trim(vm.from_address),
        from_name = Helpers.trim(vm.from_name),
        language = (
                vm.message_language :: unknown
            ) :: Protocol.NotificationLanguage,
        check = {
            enabled = vm.is_check_on == true,
            every_days = math.floor(tonumber(vm.check_days) or 0),
            at = vm.check_clock .. vm.check_offset,
            send_message = vm.check_sends == true,
            recipient_id = if vm.check_recipient == ""
                then nil
                else vm.check_recipient,
        },
    }
end

function H.check_result(vm: Vm, view: Protocol.EmailSettingsView): ()
    local last = view.last_check
    vm.check_failed = last ~= nil and not last.succeeded
    local text = i18n.tr("Ainda não testado.")
    if last then
        text = i18n.tr("Último teste: ")
            .. Texts.moment(last.at)
            .. (
                if last.succeeded
                    then i18n.tr(", funcionou")
                    else ": " .. (last.message or "")
            )
    end
    if view.next_check_at then
        text ..= i18n.tr(" · próximo: ") .. Texts.moment(view.next_check_at)
    end
    vm.check_result = text
end

function H.apply(vm: Vm, view: Protocol.EmailSettingsView): ()
    local settings = view.settings
    vm.smtp_password = ""
    vm.is_configured = settings ~= nil
    vm.password_hint = if view.password_set
        then i18n.tr("Há uma senha gravada; deixe em branco para mantê-la.")
        else ""
    H.check_result(vm, view)
    if not settings then
        return
    end
    vm.smtp_host = settings.host
    vm.smtp_port = tostring(settings.port)
    vm.smtp_security = settings.security or "starttls"
    vm.smtp_username = settings.username or ""
    vm.from_address = settings.from_address
    vm.from_name = settings.from_name or ""
    vm.message_language = settings.language or "pt-BR"
    vm.is_sending = settings.enabled ~= false
    local check = settings.check
    if check then
        vm.is_check_on = check.enabled
        vm.check_days = tostring(check.every_days)
        vm.check_clock = string.sub(check.at, 1, 5)
        vm.check_offset = string.sub(check.at, 6)
        vm.check_sends = check.send_message == true
        vm.check_recipient = check.recipient_id or ""
    end
end

function H.load(vm: Vm): ()
    local response, problem = Notifications.fetch("EmailSettingsGet")
    local view = response and response.EmailSettings
    if view then
        H.apply(vm, view)
    else
        vm.failure = problem or ""
    end
end

function H.fail(vm: Vm, problem: string?): ()
    vm.progress = ""
    vm.failure = problem or ""
    toast { message = problem or "", kind = "error" }
end

return {
    state = {
        smtp_host = "",
        smtp_port = "587",
        smtp_security = "starttls",
        security_options = json.array({}) :: { Rows.ValueOption },
        smtp_username = "",
        smtp_password = "",
        password_hint = "",
        from_address = "",
        from_name = "Rustploy",
        message_language = "pt-BR",
        language_options = json.array {
            { value = "pt-BR", label = "Português" },
            { value = "en", label = "English" },
        },
        is_sending = true,
        is_configured = false,
        is_check_on = true,
        check_days = "1",
        check_clock = "08:00",
        check_offset = "+00:00",
        check_sends = false,
        check_recipient = "",
        check_result = "",
        check_failed = false,
        progress = "",
        failure = "",
    },
    init = function(vm: Vm)
        vm.security_options = json.array {
            { value = "starttls", label = "STARTTLS (587)" },
            { value = "tls", label = "TLS (465)" },
            { value = "none", label = i18n.tr("Nenhuma, sem senha") },
        }
        vm.message_language = if string.find(
                string.lower(i18n.locale()),
                "^pt"
            )
            then "pt-BR"
            else "en"
        -- O fuso desta máquina, para "às 08:00" ser 08:00 aqui.
        local now = Texts.timestamp(date.today(), "08:00")
        vm.check_offset = if now then string.sub(now, 20) else "+00:00"
        H.load(vm)
    end,
    commands = {
        pick_security = function(vm: Vm, security: string)
            for _, port in pairs(PORTS) do
                if vm.smtp_port == port then
                    vm.smtp_port = PORTS[security] or port
                    break
                end
            end
            vm.smtp_security = security
        end,
        save = function(vm: Vm)
            vm.failure = ""
            vm.progress = i18n.tr("salvando…")
            local response, problem = Notifications.fetch {
                EmailSettingsSet = { settings = H.settings(vm) },
            }
            local view = response and response.EmailSettings
            if not view then
                H.fail(vm, problem)
                return
            end
            vm.progress = ""
            H.apply(vm, view)
            toast {
                message = i18n.tr("Servidor de e-mail salvo"),
                kind = "success",
            }
        end,
        -- Com o que está na tela, sem gravar. O e-mail vai para o primeiro
        -- destinatário; sem nenhum, só entra no servidor.
        try_connection = function(vm: Vm)
            vm.failure = ""
            vm.progress = i18n.tr("testando…")
            local listed = Notifications.fetch("EmailSettingsGet")
            local view = listed and listed.EmailSettings
            local first = view and view.recipients[1]
            local _, problem = Notifications.fetch {
                EmailSettingsTest = {
                    settings = H.settings(vm),
                    recipient_id = first and first.id,
                },
            }
            if problem ~= nil then
                H.fail(vm, problem)
                return
            end
            vm.progress = if first
                then i18n.tr("E-mail de teste enviado para ") .. first.address
                else i18n.tr(
                    "Login aceito. Falta um destinatário para testar o envio."
                )
            toast {
                message = i18n.tr("O servidor de e-mail respondeu bem"),
                kind = "success",
            }
        end,
        check_now = function(vm: Vm)
            vm.check_result = i18n.tr("testando…")
            local _, problem = Notifications.fetch { EmailSettingsTest = {} }
            if problem ~= nil then
                toast { message = problem, kind = "error" }
            else
                toast {
                    message = i18n.tr("O servidor de e-mail respondeu bem"),
                    kind = "success",
                }
            end
            local response = Notifications.fetch("EmailSettingsGet")
            local view = response and response.EmailSettings
            if view then
                H.check_result(vm, view)
            end
        end,
        clear = function(vm: Vm)
            if
                not confirm {
                    title = i18n.tr("Remover o servidor de e-mail?"),
                    message = i18n.tr(
                        "Os lembretes passam a avisar só no app. Os "
                            .. "destinatários e os modelos continuam."
                    ),
                    confirm_label = i18n.tr("Remover"),
                    destructive = true,
                }
            then
                return
            end
            local _, problem = Notifications.fetch("EmailSettingsClear")
            if problem ~= nil then
                H.fail(vm, problem)
                return
            end
            vm.smtp_host = ""
            vm.smtp_username = ""
            vm.smtp_password = ""
            vm.password_hint = ""
            vm.from_address = ""
            vm.is_configured = false
            toast {
                message = i18n.tr("Servidor de e-mail removido"),
                kind = "success",
            }
        end,
    },
}
