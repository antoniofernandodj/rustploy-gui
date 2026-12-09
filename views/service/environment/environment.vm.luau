--!strict
-- environment.vm.luau — os botões da tela; a lógica está nos handlers.

local function environment(): any
    return require("../../scripts/handlers/services/detail/environment")
end

return {
    state = {},
    commands = {
        service_secret_delete = function(_vm, arg: any)
            environment().service_secret_delete(arg)
        end,
        env_to_secret = function(_vm, arg: any)
            environment().env_to_secret(arg)
        end,
        service_secret_reveal = function(_vm, arg: any)
            environment().service_secret_reveal(arg)
        end,
        service_secret_hide = function(_vm, arg: any)
            environment().service_secret_hide(arg)
        end,
        secret_copy = function(_vm, arg: any)
            environment().secret_copy(arg)
        end,
        service_secret_to_env = function(_vm, arg: any)
            environment().service_secret_to_env(arg)
        end,
        service_secret_to_project = function(_vm, arg: any)
            environment().service_secret_to_project(arg)
        end,
        env_to_project = function(_vm, arg: any)
            environment().env_to_project(arg)
        end,
        env_delete = function(_vm, arg: any)
            environment().env_delete(arg)
        end,
        env_export = function(_vm)
            environment().env_export()
        end,
        env_text_toggle = function(_vm)
            environment().env_text_toggle()
        end,
        env_reorder = function(_vm)
            environment().env_reorder()
        end,
    },
}
