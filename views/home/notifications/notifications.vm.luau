--!strict
-- notifications.vm.luau — as abas da tela Notificações.

local Stores = require("../../scripts/infra/screen_stores")

return {
    store = Stores.notifications,
    state = {},
    commands = {
        pick_tab = function(_vm: HomeNotificationsVm, tab: string)
            Stores.notifications.set {
                notifications_tab = tab,
                notifications_editing = "",
            }
        end,
    },
}
