--!strict
-- settings.vm.luau — os botões da tela; a lógica está nos handlers.

local function settings(): any
    return require("../../scripts/handlers/settings/settings")
end

return {
    state = {},
    commands = {
        settings_tab_pick = function(_vm, arg: any)
            settings().settings_tab_pick(arg)
        end,
    },
}
