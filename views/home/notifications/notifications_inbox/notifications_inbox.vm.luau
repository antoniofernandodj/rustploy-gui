--!strict
-- notifications_inbox.vm.luau — os botões da caixa de entrada; a lógica está
-- em handlers/notifications/notifications.luau.

local Stores = require("../../../scripts/infra/screen_stores")
local Notifications =
    require("../../../scripts/handlers/notifications/notifications")
local Helpers = require("../../../scripts/support/helpers")

type Vm = HomeNotificationsNotificationsInboxVm

return {
    store = Stores.notifications,
    state = {},
    init = function(_vm: Vm)
        Notifications.load_inbox()
    end,
    commands = {
        filter_unread = function(_vm: Vm, checked: boolean | string)
            Notifications.filter_unread(Helpers.is_true(checked))
        end,
        load_more = function()
            Notifications.load_more()
        end,
        mark_read = function(_vm: Vm, id: string)
            Notifications.change {
                NotificationMarkRead = { ids = json.array { id } },
            }
        end,
        mark_all_read = function()
            Notifications.change("NotificationMarkAllRead")
        end,
        mark_handled = function(_vm: Vm, reminder_id: string, due_at: string)
            Notifications.mark_handled(reminder_id, due_at)
        end,
        send_again = function(_vm: Vm, id: string)
            Notifications.change(
                { NotificationEmailRetry = { id = id } },
                i18n.tr("O e-mail voltou para a fila")
            )
        end,
        copy_link = function(_vm: Vm, link: string)
            copy(link)
            toast { message = i18n.tr("Link copiado"), kind = "success" }
        end,
    },
}
