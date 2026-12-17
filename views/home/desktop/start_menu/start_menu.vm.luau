--!strict
-- start_menu.vm.luau — os botões do menu; a lógica está em
-- handlers/shell/start_menu.luau.

local Stores = require("../../../scripts/infra/screen_stores")
local StartMenu = require("../../../scripts/handlers/shell/start_menu")

return {
    store = Stores.of(
        Stores.desktop,
        Stores.shell,
        Stores.monitoring,
        Stores.updates_shared_2
    ),
    state = {},
    commands = {
        type_search = function(_vm: HomeDesktopStartMenuVm, text: string)
            StartMenu.type_search(text)
        end,
        submit = function(_vm: HomeDesktopStartMenuVm)
            StartMenu.submit()
        end,
        pick = function(_vm: HomeDesktopStartMenuVm, position: number)
            StartMenu.pick(position)
        end,
        open_app = function(_vm: HomeDesktopStartMenuVm, view: string)
            StartMenu.open_app(view)
        end,
        disconnect = function(_vm: HomeDesktopStartMenuVm)
            require("../../../scripts/handlers/shell/connection").disconnect()
        end,
    },
}
