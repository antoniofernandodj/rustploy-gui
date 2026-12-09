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
-- require resolve relativo a ESTE arquivo (scripts/): "infra/net/api", "helpers" e
-- "format" (só os builders de git_providers/git_repos/git_branches, reusados
-- da aba Gitea de serviço — ver handlers/services/services.luau).

local Draft = require("domain/job_draft_env")
local Api = require("infra/net/api")
local Helpers = require("support/helpers")
local JobConfig = require("handlers/jobs/job_config")
local format = require("presentation/format")

local function client(): Api.Client?
    local url = ctx.api_url or ""
    if url == "" then
        return nil
    end
    return Api.new(url, ctx.api_token)
end

local function decode(json_text: string?): { any }
    local json_decode_ok, decoded = Helpers.decode_list(json_text)
    if json_decode_ok and type(decoded) == "table" then
        return decoded
    end
    return {}
end

JobConfig.setup(function(): any
    return client()
end)

function init(): ()
    -- ctx.new_job_projects/new_job_services já chegam como JSON (semeados via
    -- data).
    ctx.new_job_projects = ctx.new_job_projects or json.array({})
    ctx.new_job_services_all = ctx.new_job_services or json.array({})
    ctx.new_job_services_filtered = json.array({})

    ctx.new_job_step = "pick_project"
    ctx.new_job_project_id = ""
    ctx.new_job_project_name = ""
    ctx.new_job_service_id = ""
    ctx.new_job_service_name = ""
    -- Variáveis do job novo (scripts/job_draft_env.luau): publicadas já
    -- aqui para o markup nunca ler chave inexistente.
    ctx.new_job_env_secret_options = json.array({})
    ctx.new_job_env_rows = json.array({})
    ctx.new_job_env_count = 0
    ctx.new_job_env_stamp = 0

    ctx.weekdays = format.weekdays()

    -- Aberta pela aba Jobs de um serviço: projeto e serviço gatilho já vêm.
    if ctx.new_job_preset_service_id and ctx.new_job_preset_service_id ~= "" then
        ctx.new_job_project_id = ctx.new_job_preset_project_id
        ctx.new_job_project_name = ctx.new_job_preset_project_name
        ctx.new_job_service_id = ctx.new_job_preset_service_id
        ctx.new_job_service_name = ctx.new_job_preset_service_name
        ctx.new_job_env_secret_options = ctx.new_job_preset_secret_options
        ctx.new_job_step = "form"
    end
end

-- ── Variáveis do job já na criação ──────────────────────────────────────────
-- O job ainda não existe, então as variáveis ficam numa lista local e vão no
-- próprio JobCreate (`env_vars`). A chave e o valor de cada linha são campos
-- sem borda que mudam a lista na hora — nada é gravado até "Criar job". "usar
-- secret" escolhe um secret do serviço gatilho ou do projeto (os do próprio
-- job só existem depois de criado: o passo seguinte cuida deles).

-- Os secrets que a variável pode usar, na ordem em que o daemon procura:
-- serviço gatilho, projeto.
local function draft_env_secret_options(): ()
    local api = client()
    local options = {}
    local seen: { [string]: boolean } = {}
    local function add(service_id: string?, suffix: string): ()
        if not api then
            return
        end
        local ok, response = api:rpc {
            SecretList = {
                project_id = ctx.new_job_project_id,
                service_id = service_id,
            },
        }
        if
            ok
            and type(response) == "table"
            and type(response.SecretNames) == "table"
        then
            for _, name in ipairs(response.SecretNames) do
                if not seen[name] then
                    seen[name] = true
                    table.insert(
                        options,
                        { name = name, label = name .. suffix }
                    )
                end
            end
        end
    end
    if (ctx.new_job_service_id or "") ~= "" then
        add(ctx.new_job_service_id, i18n.tr(" (serviço)"))
    end
    add(nil, i18n.tr(" (projeto)"))
    ctx.new_job_env_secret_options = json.encode(json.array(options))
end

function draft_env_start(): ()
    Draft.reset()
    draft_env_secret_options()
end

function new_job_env_delete(index: string): ()
    Draft.delete(tonumber(index) or 0)
end

function new_job_pick_project(project_id: string): ()
    ctx.new_job_project_id = project_id
    local name = ""
    for _, new_job_project in ipairs(decode(ctx.new_job_projects)) do
        if new_job_project.id == project_id then
            name = new_job_project.name
        end
    end
    ctx.new_job_project_name = name

    local filtered = {}
    for _, service in ipairs(decode(ctx.new_job_services_all)) do
        if service.project_id == project_id then
            table.insert(filtered, service)
        end
    end
    -- `json.array`: sem ele um projeto sem serviços sairia como `{}` (objeto),
    -- e o for-each do passo seguinte espera um array (ver Util.encode_array).
    ctx.new_job_services_filtered = json.encode(json.array(filtered))
    ctx.new_job_step = "pick_service"
end

function new_job_pick_service(service_id: string): ()
    ctx.new_job_service_id = service_id
    local name = ""
    for _, service in ipairs(decode(ctx.new_job_services_filtered)) do
        if service.id == service_id then
            name = service.name
        end
    end
    ctx.new_job_service_name = name
    ctx.new_job_step = "form"
    draft_env_start()
end

-- Job 100% autônomo: sem serviço gatilho, só as env vars do projeto.
function new_job_pick_no_service(): ()
    ctx.new_job_service_id = ""
    ctx.new_job_service_name = i18n.tr("nenhum (autônomo)")
    ctx.new_job_step = "form"
    draft_env_start()
end

function new_job_back(): ()
    if ctx.new_job_step == "form" then
        ctx.new_job_step = "pick_service"
    elseif ctx.new_job_step == "pick_service" then
        ctx.new_job_step = "pick_project"
    end
end

function cancel(): ()
    close_window()
end
