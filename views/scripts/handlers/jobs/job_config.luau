--!strict
--!nolint FunctionUnused
-- job_config.luau — o formulário de configuração de um job (fonte, main
-- service, recorrência). `form` é o `vm` de components/job_form.component.gv,
-- que declara os campos usados aqui.

local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local Api = require("../../infra/net/api")

local M = {}

-- O cliente da API: o do app principal (`State.api`, montado ao conectar) ou,
-- numa janela isolada (o "Novo job"), um novo a partir da conexão que o pai
-- semeou no store `api`/`credential`.
function M.client(): any
    if State.api then
        return State.api
    end
    local url = Stores.api.api_url or ""
    if url == "" then
        return nil
    end
    return Api.new(url, Stores.credential.api_token)
end

-- ── Fonte do compose: Compose (colado) x Git (picker conta→repo→branch) ──
-- Idêntico a gitea_provider_pick/gitea_repo_pick de
-- handlers/services/services.luau, só que dentro desta janela isolada (não
-- pode buscar no init(), mas ações despachadas por clique/on_change chegam ao
-- executor normalmente).

return M
