--!strict
--!nolint FunctionUnused
-- job_config.luau — o formulário de configuração de um job (fonte, main
-- service, recorrência). `form` é o `vm` de components/job_form.component.gv,
-- que declara os campos usados aqui.

local M = {}

local function no_api(): any
    return nil
end

local get_api: () -> any = no_api

function M.client(): any
    return get_api()
end

function M.setup(provider: () -> any): ()
    get_api = provider
end

-- ── Fonte do compose: Compose (colado) x Git (picker conta→repo→branch) ──
-- Idêntico a gitea_provider_pick/gitea_repo_pick de
-- handlers/services/services.luau, só que dentro desta janela isolada (não
-- pode buscar no init(), mas ações despachadas por clique/on_change chegam ao
-- executor normalmente).

return M
