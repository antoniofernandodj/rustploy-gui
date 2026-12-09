--!strict
-- project_env.vm.luau — os botões da tela; a lógica está nos handlers.

local function projects(): any
    return require("../../scripts/handlers/projects/projects")
end

local function secrets(): any
    return require("../../scripts/handlers/projects/secrets")
end

return {
    state = {},
    commands = {
        project_env_delete = function(_vm, arg: any)
            projects().project_env_delete(arg)
        end,
        project_env_reorder = function(_vm)
            projects().project_env_reorder()
        end,
        project_env_text_toggle = function(_vm)
            projects().project_env_text_toggle()
        end,
        project_env_export = function(_vm)
            projects().project_env_export()
        end,
        project_env_to_secret = function(_vm, arg: any)
            secrets().project_env_to_secret(arg)
        end,
        project_secret_to_env = function(_vm, arg: any)
            secrets().project_secret_to_env(arg)
        end,
        project_env_to_service = function(_vm, arg: any)
            secrets().project_env_to_service(arg)
        end,
    },
}
