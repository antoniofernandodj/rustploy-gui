--!strict
-- project_env.vm.luau — os botões da tela; a lógica está nos handlers.

local H = {}

local function projects(): any
    return require("../../scripts/handlers/projects/projects")
end

local function secrets(): any
    return require("../../scripts/handlers/projects/secrets")
end

local Mod = require("../../scripts/handlers/projects/secrets")

function H.project_env_to_secret(key: string): ()
    local confirmed = confirm {
        title = i18n.tr("Mover para secret?"),
        message = i18n.tr('O valor de "') .. key .. i18n.tr(
            '" passa a ser guardado cifrado.'
        ),
        confirm_label = i18n.tr("Mover para secret"),
    }
    if not confirmed then
        return
    end
    Mod.project_move(
        "EnvToSecret",
        key,
        nil,
        i18n.tr("Variável movida para secret: ")
    )
end

function H.project_env_to_service(key: string): ()
    local service_id = Mod.target_service()
    if service_id == nil then
        return
    end
    local confirmed = confirm {
        title = i18n.tr("Mover para o serviço?"),
        message = i18n.tr('A variável "')
            .. key
            .. i18n.tr(
                '" vai para o serviço escolhido; os outros serviços e jobs '
                    .. "deixam de herdá-la."
            ),
        confirm_label = i18n.tr("Mover para o serviço"),
    }
    if not confirmed then
        return
    end
    Mod.project_move(
        "EnvProjectToService",
        key,
        service_id,
        i18n.tr("Variável movida para o serviço: ")
    )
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
            H.project_env_to_secret(arg)
        end,
        project_secret_to_env = function(_vm, arg: any)
            secrets().project_secret_to_env(arg)
        end,
        project_env_to_service = function(_vm, arg: any)
            H.project_env_to_service(arg)
        end,
    },
}
