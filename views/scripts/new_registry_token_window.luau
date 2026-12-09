--!strict
--!nolint FunctionUnused
-- new_registry_token_window.luau — script da JANELA "Novo token do registry",
-- um motor Glacier próprio e ISOLADO do app principal (aberto via open_window
-- por home/runtime/registry/registry.vm.luau::registry_open_token_window). Recebe a conexão
-- (api_url/api_token) e o host do registry (registry_host) já conhecidos pela
-- janela principal, semeados via open_window({ data = ... }).
--
-- require resolve relativo a ESTE arquivo (scripts/): "infra/net/api" e "helpers".

function init(): ()
    -- ctx.registry_host já chega pronto (semeado via data).
    ctx.registry_host = ctx.registry_host or "127.0.0.1:5100"

    ctx.new_registry_token_step = "form"
    ctx.new_registry_token_scopes = {
        { id = "pull", label = i18n.tr("Somente leitura (pull)") },
        { id = "push", label = i18n.tr("Leitura e escrita (push)") },
    }
    ctx.new_registry_token_error = ""
    ctx.new_registry_token_message = ""
    ctx.new_registry_token_busy = false
end
