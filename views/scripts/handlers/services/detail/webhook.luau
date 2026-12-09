--!strict
--!nolint FunctionUnused
-- handlers/services/detail/webhook.luau — webhook de deploy.
-- Parte de handlers/services/services.luau (a fachada); as funções ficam em `M`
-- (detail/hub.luau), a tabela única que os consumidores e os testes enxergam.

local State = require("../../../infra/state")
local format = require("../../../presentation/format")
local M = require("hub")

-- A URL do webhook é longa (base + service_id + token de 48 hex). Exibida
-- inteira, ela estoura o card em janelas estreitas e passa por cima do painel
-- ao lado. A tela mostra a versão truncada; o valor completo fica em
-- `service_webhook_url` para o clipboard (e no tooltip).
function M.set_webhook_url(url: string): ()
    ctx.service_webhook_url = url
    ctx.service_webhook_url_short = format.ellipsis(url, 46)
end

-- Regenerar invalida o token antigo NA HORA: qualquer webhook já cadastrado no
-- GitHub/Gitea/Docker Hub com a URL anterior passa a receber 401. Por isso
-- passa pelo confirm.
function M.regenerate_webhook(): ()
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
    local service_id = ctx.selected_service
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
        M.set_webhook_url(regenerate_webhook_token_response.WebhookUrl)
        ctx.service_action_message = i18n.tr("token do webhook regenerado")
        toast {
            message = tostring(i18n.tr("Token do webhook regenerado")),
            kind = "success",
        }
    else
        local error_message = type(regenerate_webhook_token_response)
                    == "string"
                and regenerate_webhook_token_response
            or i18n.tr("falha ao regenerar o token")
        ctx.service_action_message = i18n.tr("erro: ") .. error_message
        toast { message = tostring(error_message), kind = "error" }
    end
end

return M
