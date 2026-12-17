--!strict
-- presentation/registry_view.luau — a lista de tokens do registry no store
-- `registry` (`registry_tokens`, `registry_tokens_count`). Não vem no snapshot
-- (tela de baixo tráfego): busca ao entrar na sub-aba Registry, depois de
-- criar (aviso da janela de token) e de revogar. Tem de rodar num
-- comando/handler, não numa `init` de ViewModel (a init não pode esperar a
-- rede).

local Stores = require("../infra/screen_stores")
local State = require("../infra/state")
local format = require("./format")
local registry_api = require("../domain/registry_api")

local M = {}

function M.refresh_tokens(): ()
    local api = State.api
    if not api then
        return
    end
    local response = registry_api.token_list(api)
    if response and response.RegistryTokens then
        Stores.registry.set(
            "registry_tokens",
            format.registry_tokens(response.RegistryTokens)
        )
        Stores.registry.set {
            registry_tokens_count = #response.RegistryTokens,
        }
    end
end

return M
