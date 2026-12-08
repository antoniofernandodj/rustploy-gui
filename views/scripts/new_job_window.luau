--!strict
--!nolint FunctionUnused
-- new_job_window.luau — script da JANELA "Novo job", um motor Glacier próprio
-- e ISOLADO do app principal (aberto via open_window por
-- handlers/jobs.luau::open_new_job_window). Recebe a conexão (api_url/
-- api_token) e os catálogos de projetos/serviços JÁ BUSCADOS pela janela
-- principal, semeados via open_window({ data = ... }) — um `fetch` rodado no
-- `init()` é descartado pelo motor (só ações despachadas chegam ao
-- executor), mesma razão de `new_service_window.luau`.
--
-- require resolve relativo a ESTE arquivo (scripts/): "net/api", "helpers" e
-- "format" (só os builders de git_providers/git_repos/git_branches, reusados
-- da aba Gitea de serviço — ver handlers/services.luau).

local Api = require("net/api")
local Helpers = require("helpers")
local JobConfig = require("job_config")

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
    ctx.new_job_name = ""
    ctx.new_job_description = ""
    -- Variáveis do job novo (lista local, ver draft_env_start): publicadas já
    -- aqui para o markup nunca ler chave inexistente.
    ctx.new_job_env_key = ""
    ctx.new_job_env_value = ""
    ctx.new_job_env_is_secret = false
    ctx.new_job_env_secret_options = json.array({})
    ctx.new_job_env_rows = json.array({})
    ctx.new_job_env_count = 0

    ctx.new_job_busy = false
    ctx.new_job_message = ""
    JobConfig.reset()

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

type DraftEnv = { key: string, value: string, secret: string? }
local draft_env: { DraftEnv } = {}

local function draft_env_publish(): ()
    local rows = {}
    for index, env_var in ipairs(draft_env) do
        local base = "new_job_env_row_" .. tostring(index)
        ctx[base .. "_key"] = env_var.key
        ctx[base .. "_value"] = env_var.value
        table.insert(rows, {
            index = tostring(index),
            key = env_var.key,
            secret = env_var.secret or "",
            is_secret = env_var.secret ~= nil and true or false,
            bind_key = base .. "_key",
            bind_value = base .. "_value",
        })
    end
    ctx.new_job_env_rows = json.encode(json.array(rows))
    ctx.new_job_env_count = #draft_env
end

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
    draft_env = {}
    ctx.new_job_env_key = ""
    ctx.new_job_env_value = ""
    ctx.new_job_env_is_secret = false
    draft_env_publish()
    draft_env_secret_options()
end

function new_job_env_use_secret(value: any): ()
    ctx.new_job_env_is_secret = Helpers.is_true(value) and true or false
    ctx.new_job_env_value = ""
end

function new_job_env_add(): ()
    local key = Helpers.trim(ctx.new_job_env_key)
    local value = ctx.new_job_env_value or ""
    if key == "" then
        toast { message = i18n.tr("Informe a chave (KEY)"), kind = "warning" }
        return
    end
    local secret: string? = nil
    if Helpers.is_true(ctx.new_job_env_is_secret) then
        secret = Helpers.trim(value)
        if secret == "" then
            toast { message = i18n.tr("escolha um secret"), kind = "warning" }
            return
        end
        value = ""
    end
    -- A mesma chave duas vezes: a nova substitui a antiga, como no painel de
    -- um job já criado.
    local kept: { DraftEnv } = {}
    for _, env_var in ipairs(draft_env) do
        if env_var.key ~= key then
            table.insert(kept, env_var)
        end
    end
    table.insert(kept, { key = key, value = value, secret = secret })
    draft_env = kept
    ctx.new_job_env_key = ""
    ctx.new_job_env_value = ""
    ctx.new_job_env_is_secret = false
    draft_env_publish()
end

function new_job_env_delete(index: string): ()
    local position = tonumber(index)
    if position and draft_env[position] then
        table.remove(draft_env, position)
        draft_env_publish()
    end
end

function new_job_env_row_key(index: string, value: string): ()
    local env_var = draft_env[tonumber(index) or 0]
    if env_var then
        env_var.key = value or ""
        ctx["new_job_env_row_" .. index .. "_key"] = env_var.key
    end
end

function new_job_env_row_value(index: string, value: string): ()
    local env_var = draft_env[tonumber(index) or 0]
    if env_var then
        env_var.value = value or ""
        ctx["new_job_env_row_" .. index .. "_value"] = env_var.value
    end
end

-- As linhas como o JobCreate as quer (`{ key, value = { Plain } | { Secret }
-- }`); chave vazia sai.
local function draft_env_vars(): any
    local vars = json.array({})
    for _, env_var in ipairs(draft_env) do
        local key = Helpers.trim(env_var.key)
        if key ~= "" then
            table.insert(vars, {
                key = key,
                value = env_var.secret and { Secret = env_var.secret }
                    or { Plain = env_var.value },
            })
        end
    end
    return vars
end

-- onChange dos inputs (mesma convenção `field:<chave>` do app principal).
function field(key: string?, value: string?): ()
    if key then
        ctx[key] = value or ""
    end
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

function new_job_create(): ()
    local api = client()
    if not api then
        ctx.new_job_error =
            i18n.tr("sem conexão — reabra a janela pelo app")
        return
    end
    local name = Helpers.trim(ctx.new_job_name)
    if name == "" then
        ctx.new_job_error = i18n.tr("informe um nome")
        return
    end
    local config = JobConfig.collect()
    if not config then
        return
    end

    ctx.new_job_message = i18n.tr("criando…")
    ctx.new_job_busy = true
    local save_ok, save_response = api:rpc_checked {
        JobCreate = {
            project_id = ctx.new_job_project_id,
            trigger_service_id = ctx.new_job_service_id,
            name = name,
            description = Helpers.trim(ctx.new_job_description),
            compose = config.compose,
            git_source = config.git_source,
            main_service = config.main_service,
            env_vars = draft_env_vars(),
            env_comments = json.array({}),
            recurrence = config.recurrence,
        },
    }
    ctx.new_job_busy = false
    if not save_ok then
        ctx.new_job_message = ""
        ctx.new_job_error = "erro: " .. tostring(save_response)
        return
    end

    -- O app abre a tela do job criado (é lá que ficam variáveis e secrets).
    local job = (type(save_response) == "table" and save_response.Job) or {}
    broadcast("job_created", { id = job.id, name = job.name or name })
    close_window()
end

function cancel(): ()
    close_window()
end
