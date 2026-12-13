--!strict
-- web.vm.luau — os botões da tela; a lógica está nos handlers.

local Screens = require("../../../scripts/infra/screen_stores")
local State = require("../../../scripts/infra/state")
local function copy(): any
    return require("../../../scripts/handlers/services/detail/copy")
end

return {
    store = { Screens.web, Screens.settings_shared },
    state = {},
    commands = {
        copy_value = function(_vm, value: any)
            copy().copy_value(value)
        end,
        -- O token inteiro não vai para a tela (ela mostra o resumo): vem da
        -- sessão.
        copy_access_key = function(_vm)
            copy().copy_value(State.session.server_access_key)
        end,
    },
}
