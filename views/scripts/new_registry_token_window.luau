--!strict
--!nolint FunctionUnused
-- new_registry_token_window.luau — script da JANELA "Novo token do registry",
-- um motor Glacier próprio e ISOLADO do app principal (aberto via open_window
-- por home/runtime/registry/registry.vm.luau::registry_open_token_window).
-- Recebe a conexão (api_url/api_token) e o host do registry
-- (`store.registry.registry_host`) já conhecidos pela janela principal,
-- semeados via open_window({ data = ... }).
--
-- require resolve relativo a ESTE arquivo (scripts/): "infra/net/api" e
-- "helpers".

local Screens = require("infra/screen_stores")
function init(): ()
    -- O host chega semeado pelo pai; sem ele, o registry local.
    if Screens.registry.registry_host == "" then
        Screens.registry.registry_host = "127.0.0.1:5100"
    end

    Screens.registry_token_steps.new_registry_token_step = "form"
    Screens.registry_token_steps.new_registry_token_scopes = {
        { id = "pull", label = i18n.tr("Somente leitura (pull)") },
        { id = "push", label = i18n.tr("Leitura e escrita (push)") },
    }
    Screens.registry_token_steps.new_registry_token_error = ""
    Screens.registry_token_steps.new_registry_token_message = ""
    Screens.registry_token_steps.new_registry_token_busy = false
end
