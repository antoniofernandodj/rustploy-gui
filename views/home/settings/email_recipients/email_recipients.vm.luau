--!strict
-- email_recipients.vm.luau — cadastro dos destinatários dos e-mails.

local Protocol = require("../../../scripts/types/protocol")
local Helpers = require("../../../scripts/support/helpers")
local Notifications =
    require("../../../scripts/handlers/notifications/notifications")

type Vm = HomeSettingsEmailRecipientsVm

return {
    state = {
        person = "",
        mailbox = "",
    },
    queries = {
        recipients = {
            run = function(
                _vm: Vm,
                signal: AbortController
            ): { Protocol.EmailRecipient }
                local response, problem =
                    Notifications.fetch("EmailSettingsGet", signal)
                if not response then
                    error(problem or "", 0)
                end
                local view = response.EmailSettings
                return json.array((view and view.recipients) or {})
            end,
        },
    },
    commands = {
        add = function(vm: Vm)
            local address = Helpers.trim(vm.mailbox)
            local name = Helpers.trim(vm.person)
            if
                Notifications.change({
                    EmailRecipientSave = {
                        recipient = {
                            id = "",
                            name = if name == "" then address else name,
                            address = address,
                        },
                    },
                }, i18n.tr("Destinatário salvo"))
            then
                vm.person = ""
                vm.mailbox = ""
                vm:reload("recipients")
            end
        end,
        send_test = function(_vm: Vm, id: string, address: string)
            Notifications.change(
                { EmailSettingsTest = { recipient_id = id } },
                i18n.tr("E-mail de teste enviado para ") .. address
            )
        end,
        remove = function(vm: Vm, id: string, address: string)
            if
                confirm {
                    title = i18n.tr("Remover o destinatário?"),
                    message = address,
                    confirm_label = i18n.tr("Remover"),
                    destructive = true,
                }
                and Notifications.change(
                    { EmailRecipientDelete = { id = id } },
                    i18n.tr("Destinatário removido")
                )
            then
                vm:reload("recipients")
            end
        end,
    },
}
