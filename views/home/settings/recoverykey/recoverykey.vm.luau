--!strict
-- recoverykey.vm.luau — os botões da tela; a lógica está nos handlers.

local function recovery_key(): any
    return require("../../../scripts/handlers/settings/recovery_key")
end

return {
    state = {},
    commands = {
        recovery_key_save_again = function(_vm)
            recovery_key().recovery_key_save_again()
        end,
        recovery_key_copy = function(_vm)
            recovery_key().recovery_key_copy()
        end,
        recovery_key_dismiss = function(_vm)
            recovery_key().recovery_key_dismiss()
        end,
    },
}
