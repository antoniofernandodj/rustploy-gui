--!strict
-- project_secrets.vm.luau — os botões da tela; a lógica está nos handlers.

local Stores = require("../../scripts/infra/screen_stores")
local H = {}

local function secrets()
    return require("../../scripts/handlers/projects/secrets")
end

local function environment()
    return require("../../scripts/handlers/services/detail/environment")
end

local Mod = require("../../scripts/handlers/projects/secrets")
local State = require("../../scripts/infra/state")
local Stream = require("../../scripts/handlers/shell/stream")

function H.secret_delete(name: string): ()
    local project_id = Stores.selection_project.selected_project_id or ""
    if project_id == "" or name == "" then
        return
    end
    local confirmed = confirm {
        title = i18n.tr("Remover secret?"),
        message = i18n.tr(
            "O valor cifrado será apagado e não há como recuperá-lo. "
                .. 'Variáveis que referenciam "'
        )
            .. name
            .. i18n.tr('" passarão a receber valor vazio no próximo deploy.'),
        confirm_label = i18n.tr("Remover secret"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    local api = State.api
    if not api then
        return
    end
    local secret_delete_ok, secret_delete_response = api:rpc_checked {
        SecretDelete = { project_id = project_id, name = name },
    }
    if secret_delete_ok then
        toast {
            message = tostring(i18n.tr("Secret removido")),
            kind = "success",
        }
        Stream.refresh_now()
    else
        toast { message = tostring(secret_delete_response), kind = "error" }
    end
end

function H.project_secret_to_service(name: string): ()
    local service_id = Mod.target_service()
    if service_id == nil then
        return
    end
    local confirmed = confirm {
        title = i18n.tr("Mover para o serviço?"),
        message = i18n.tr('O secret "')
            .. name
            .. i18n.tr(
                '" vai para o serviço escolhido; os outros serviços e jobs '
                    .. "deixam de enxergá-lo."
            ),
        confirm_label = i18n.tr("Mover para o serviço"),
    }
    if not confirmed then
        return
    end
    Mod.project_move(
        "ProjectSecretToService",
        name,
        service_id,
        i18n.tr("Secret movido para o serviço: ")
    )
end

function H.secret_reveal(name: string): ()
    local project_id = Stores.selection_project.selected_project_id or ""
    local api = State.api
    if project_id == "" or name == "" or not api then
        return
    end
    local confirmed = confirm {
        title = i18n.tr("Ver o valor do secret?"),
        message = i18n.tr('O valor de "')
            .. name
            .. i18n.tr(
                '" vai aparecer na tela. O acesso fica registrado na '
                    .. "auditoria do servidor (quem, qual secret e quando; "
                    .. "nunca o valor)."
            ),
        confirm_label = i18n.tr("Ver valor"),
    }
    if not confirmed then
        return
    end
    local reveal_ok, reveal_response = api:rpc {
        SecretReveal = { project_id = project_id, name = name },
    }
    if
        not reveal_ok
        or type(reveal_response) ~= "table"
        or reveal_response.SecretValue == nil
    then
        toast { message = tostring(reveal_response), kind = "error" }
        return
    end
    State.revealed_secrets["project:" .. name] =
        reveal_response.SecretValue :: string
    Stream.refresh_now()
end

function H.secret_hide(name: string): ()
    State.revealed_secrets["project:" .. name] = nil
    Stream.refresh_now()
end

return {
    store = Stores.of(
        Stores.add_env_form_shared,
        Stores.job_env_panel_shared,
        Stores.project_env_shared,
        Stores.project_secrets_shared,
        Stores.selection_project
    ),
    state = {},
    commands = {
        secret_copy = function(_vm: ShellProjectSecretsVm, arg: string)
            environment().secret_copy(arg)
        end,
        secret_delete = function(_vm: ShellProjectSecretsVm, arg: string)
            H.secret_delete(arg)
        end,
        project_secret_to_env = function(
            _vm: ShellProjectSecretsVm,
            arg: string
        )
            secrets().project_secret_to_env(arg)
        end,
        project_secret_to_service = function(
            _vm: ShellProjectSecretsVm,
            arg: string
        )
            H.project_secret_to_service(arg)
        end,
        secret_reveal = function(_vm: ShellProjectSecretsVm, arg: string)
            H.secret_reveal(arg)
        end,
        secret_hide = function(_vm: ShellProjectSecretsVm, arg: string)
            H.secret_hide(arg)
        end,
    },
}
