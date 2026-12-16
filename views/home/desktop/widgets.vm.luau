local Stores = require("../../scripts/infra/screen_stores")
local Layout = require("../../scripts/handlers/shell/desktop_layout")

return {
    store = Stores.of(Stores.desktop),
    init = function()
        Layout.refresh()
    end,
    commands = {
        set_widget = function(_vm: any, name: string, checked: boolean | string)
            Layout.set_widget(name, checked)
        end,
    },
}
