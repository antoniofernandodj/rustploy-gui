--!strict
-- recover.vm.luau — os botões da tela; a lógica está nos handlers.

local function recover(): any
    return require("../../../scripts/handlers/settings/recover")
end

return {
    state = {},
    commands = {
        recover_run = function(_vm)
            recover().recover_run()
        end,
        recover_cancel = function(_vm)
            recover().recover_cancel()
        end,
    },
}
