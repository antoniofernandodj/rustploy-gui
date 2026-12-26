--!strict
-- reminders.vm.luau — os botões da lista de lembretes; a lógica está em
-- handlers/notifications/notifications.luau.

local Stores = require("../../../scripts/infra/screen_stores")
local Notifications =
    require("../../../scripts/handlers/notifications/notifications")

type Vm = HomeNotificationsRemindersVm

return {
    store = Stores.notifications,
    state = {},
    init = function(_vm: Vm)
        Notifications.load_reminders()
    end,
    commands = {
        edit = function(_vm: Vm, id: string)
            Stores.notifications.set { notifications_editing = id }
        end,
        mark_handled = function(_vm: Vm, id: string, due_at: string)
            Notifications.mark_handled(id, due_at)
        end,
        save_calendar = function(_vm: Vm, id: string)
            Notifications.save_calendar(id)
        end,
        remove = function(_vm: Vm, id: string, heading: string)
            if
                confirm {
                    title = i18n.tr("Remover o lembrete?"),
                    message = string.format(
                        i18n.tr('"%s" não avisa mais.'),
                        heading
                    ),
                    confirm_label = i18n.tr("Remover"),
                    destructive = true,
                }
            then
                Notifications.change(
                    { ReminderDelete = { id = id } },
                    i18n.tr("Lembrete removido")
                )
            end
        end,
    },
}
