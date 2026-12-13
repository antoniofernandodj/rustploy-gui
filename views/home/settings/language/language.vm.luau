--!strict
-- language.vm.luau — os botões da tela; a lógica está nos handlers.

local Screens = require("../../../scripts/infra/screen_stores")

local function language(): any
    return require("../../../scripts/handlers/settings/language")
end

return {
    store = Screens.language,
    state = {},
    commands = {
        language_select_english = function(_vm)
            language().language_select_english()
        end,
        language_select_portuguese = function(_vm)
            language().language_select_portuguese()
        end,
    },
}
