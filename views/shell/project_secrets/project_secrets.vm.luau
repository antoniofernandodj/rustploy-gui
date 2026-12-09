--!strict
-- project_secrets.vm.luau — os botões da tela; a lógica está nos handlers.

local function secrets(): any
    return require("../../scripts/handlers/projects/secrets")
end

local function environment(): any
    return require("../../scripts/handlers/services/detail/environment")
end

return {
    state = {},
    commands = {
        secret_copy = function(_vm, arg: any)
            environment().secret_copy(arg)
        end,
        secret_delete = function(_vm, arg: any)
            secrets().secret_delete(arg)
        end,
        project_secret_to_env = function(_vm, arg: any)
            secrets().project_secret_to_env(arg)
        end,
        project_secret_to_service = function(_vm, arg: any)
            secrets().project_secret_to_service(arg)
        end,
        secret_reveal = function(_vm, arg: any)
            secrets().secret_reveal(arg)
        end,
        secret_hide = function(_vm, arg: any)
            secrets().secret_hide(arg)
        end,
    },
}
