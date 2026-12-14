--!strict
-- deployments.vm.luau — os botões da tela; a lógica está nos handlers.

local Stores = require("../../scripts/infra/screen_stores")
local H = {}

local function releases()
    return require("../../scripts/handlers/services/detail/releases")
end

local Mod = require("../../scripts/handlers/services/services")
local State = require("../../scripts/infra/state")

-- Abre os build logs de um deployment numa JANELA à parte (mesma janela
-- genérica dos runtime logs — ver open_logs_window). Busca o histórico na hora
-- via GetBuildLogs (ação despachada → fetch funciona) e semeia; a janela então
-- segue ao vivo pelo endpoint dedicado /api/deployments/<id>/build-logs. Isola
-- o custo de rolar milhares de linhas de build fora da árvore da janela
-- principal.
function H.deployment_logs(deployment_id: string): ()
    if not deployment_id or deployment_id == "" then
        return
    end
    local seed = json.array({})
    local api = State.api
    if api then
        local get_build_logs_ok, get_build_logs_response =
            api:rpc { GetBuildLogs = { deployment_id = deployment_id } }
        if get_build_logs_ok and get_build_logs_response.BuildLogs then
            seed = json.array(get_build_logs_response.BuildLogs)
        end
    end
    open_window {
        component = "log",
        size = "900 560",
        decorations = false,
        title = i18n.tr("Build — ") .. string.sub(deployment_id, 1, 12),
        resizable = true,
        data = {
            ["store.api.api_url"] = Stores.api.api_url or "",
            ["store.credential.api_token"] = Stores.credential.api_token or "",
            ["store.log_window.log_window_title"] = i18n.tr("Build logs · ")
                .. string.sub(deployment_id, 1, 12),
            ["store.log_window.log_window_stream_url"] = "/api/deployments/"
                .. deployment_id
                .. "/build-logs",
            ["store.log_window.log_window_seed"] = seed,
        },
    }
end

function H.delete_deployment(deployment_id: string): ()
    local confirmed = confirm {
        title = i18n.tr("Remover deployment?"),
        message = i18n.tr(
            "O registro do deployment e seus build logs serão removidos. Essa "
                .. "ação não pode ser desfeita."
        ),
        confirm_label = i18n.tr("Remover"),
        destructive = true,
    }

    if not confirmed then
        return
    end

    local api = State.api
    if not api then
        return
    end
    local deploy_delete_ok, deploy_delete_response =
        api:rpc_checked { DeployDelete = { deployment_id = deployment_id } }
    Stores.advanced_shared_2.set(
        "service_action_message",
        deploy_delete_ok and i18n.tr("deployment removido")
            or ("erro: " .. deploy_delete_response)
    )
    if not deploy_delete_ok then
        toast { message = tostring(deploy_delete_response), kind = "error" }
    end
    Mod.fetch_service_detail(Stores.selection_service.selected_service)
end

-- Regenerar invalida o token antigo NA HORA: qualquer webhook já cadastrado no
-- GitHub/Gitea/Docker Hub com a URL anterior passa a receber 401. Por isso
-- passa pelo confirm.
function H.regenerate_webhook(): ()
    local confirmed = confirm {
        title = i18n.tr("Regenerar token do webhook?"),
        message = i18n.tr(
            "A URL atual para de funcionar imediatamente. Você precisará "
                .. "recadastrá-la no provedor (GitHub, Gitea, Docker Hub…)."
        ),
        confirm_label = i18n.tr("Regenerar"),
        destructive = true,
    }

    if not confirmed then
        return
    end

    local api = State.api
    local service_id = Stores.selection_service.selected_service
    if not api or service_id == "" then
        return
    end
    local regenerate_webhook_token_ok, regenerate_webhook_token_response =
        api:rpc_checked {
            RegenerateWebhookToken = {
                service_id = service_id,
            },
        }
    if
        regenerate_webhook_token_ok
        and type(regenerate_webhook_token_response) == "table"
        and regenerate_webhook_token_response.WebhookUrl
    then
        Mod.set_webhook_url(regenerate_webhook_token_response.WebhookUrl)
        Stores.advanced_shared_2.set {
            service_action_message = i18n.tr("token do webhook regenerado"),
        }
        toast {
            message = tostring(i18n.tr("Token do webhook regenerado")),
            kind = "success",
        }
    else
        local error_message = type(regenerate_webhook_token_response)
                    == "string"
                and regenerate_webhook_token_response
            or i18n.tr("falha ao regenerar o token")
        Stores.advanced_shared_2.set {
            service_action_message = i18n.tr("erro: ") .. error_message,
        }
        toast { message = tostring(error_message), kind = "error" }
    end
end

return {
    store = Stores.deployments,
    state = {},
    commands = {
        deployment_logs = function(_vm: ServiceDeploymentsVm, arg: string)
            H.deployment_logs(arg)
        end,
        delete_deployment = function(_vm: ServiceDeploymentsVm, arg: string)
            H.delete_deployment(arg)
        end,
        release_compare = function(_vm: ServiceDeploymentsVm, arg: string)
            releases().release_compare(arg)
        end,
        release_diff_close = function(_vm: ServiceDeploymentsVm)
            releases().release_diff_close()
        end,
        release_rollback = function(_vm: ServiceDeploymentsVm, arg: string)
            releases().release_rollback(arg)
        end,
        regenerate_webhook = function(_vm: ServiceDeploymentsVm)
            H.regenerate_webhook()
        end,
    },
}
