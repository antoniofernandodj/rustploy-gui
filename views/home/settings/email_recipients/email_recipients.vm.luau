--!strict
-- email_recipients.vm.luau — cadastro dos destinatários dos e-mails.

local Protocol = require("../../../scripts/types/protocol")
local Helpers = require("../../../scripts/support/helpers")
local Notifications =
    require("../../../scripts/handlers/notifications/notifications")

type Vm = HomeSettingsEmailRecipientsVm

local H = {}

function H.load(vm: Vm): ()
    local response = Notifications.fetch("EmailSettingsGet")
    local view = response and response.EmailSettings
    local rows: { Protocol.EmailRecipient } = json.array({})
    for _, recipient in ipairs((view and view.recipients) or {}) do
        table.insert(rows, recipient)
    end
    vm.recipient_rows = rows
end

return {
    state = {
        recipient_rows = json.array({}) :: { Protocol.EmailRecipient },
        person = "",
        mailbox = "",
    },
    init = function(vm: Vm)
        H.load(vm)
    end,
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
                H.load(vm)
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
                H.load(vm)
            end
        end,
    },
}
