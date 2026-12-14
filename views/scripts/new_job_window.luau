--!strict
--!nolint FunctionUnused
-- new_job_window.luau — script da JANELA "Novo job", um motor Glacier próprio
-- e ISOLADO do app principal (aberto via open_window por
-- handlers/jobs/jobs.luau::open_new_job_window). Recebe a conexão (api_url/
-- api_token) e os catálogos de projetos/serviços JÁ BUSCADOS pela janela
-- principal, semeados via open_window({ data = ... }) — um `fetch` rodado no
-- `init()` é descartado pelo motor (só ações despachadas chegam ao
-- executor), mesma razão de `new_service_window.luau`.
--
-- require resolve relativo a ESTE arquivo (scripts/): "infra/net/api",
-- "helpers" e "format" (só os builders de
-- git_providers/git_repos/git_branches, reusados da aba Gitea de serviço — ver
-- handlers/services/services.luau).

local Stores = require("infra/screen_stores")
local Api = require("infra/net/api")
local JobConfig = require("handlers/jobs/job_config")
local format = require("presentation/format")

local function client(): Api.Client?
    local url = Stores.api.api_url or ""
    if url == "" then
        return nil
    end
    return Api.new(url, Stores.credential.api_token)
end

JobConfig.setup(function(): any
    return client()
end)

function init(): ()
    -- Os catálogos e o preset chegam no store `new_job_window` (semeados via
    -- data); o padrão de cada campo cobre o que o pai não mandou.
    -- Variáveis do job novo (scripts/job_draft_env.luau): publicadas já
    -- aqui para o markup nunca ler chave inexistente.
    Stores.new_job_env_add.set { new_job_env_secret_options = json.array({}) }
    Stores.job_form.set {
        new_job_env_rows = json.array({}),
        new_job_env_count = 0,
        new_job_env_stamp = 0,
    }

    Stores.job_form_shared.set("weekdays", format.weekdays())

    -- Aberta pela aba Jobs de um serviço: os secrets vêm semeados.
    local preset = Stores.new_job_window
    if preset.new_job_preset_service_id ~= "" then
        Stores.new_job_env_add.set(
            "new_job_env_secret_options",
            preset.new_job_preset_secret_options
        )
    end
end
