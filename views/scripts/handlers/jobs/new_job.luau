--!strict
-- handlers/jobs/new_job.luau — "Criar job" da janela "Novo job". Os campos vêm do
-- `vm` (job_form.component.gv); projeto e serviço gatilho ficam
-- no `ctx` da janela; as variáveis, em job_draft_env.luau.

local Api = require("../../infra/net/api")
local Helpers = require("../../support/helpers")
local JobConfig = require("./job_config")
local Draft = require("../../domain/job_draft_env")

local M = {}

-- Os secrets que uma variável do rascunho pode usar, na ordem em que o daemon procura: serviço gatilho, projeto.
local function draft_env_secret_options(
    connection: { api_url: string, api_token: string },
    project_id: string,
    service_id: string
): ()
    local url = connection.api_url
    local api = if url ~= "" then Api.new(url, connection.api_token) else nil
    local options = {}
    local seen: { [string]: boolean } = {}
    local function add(scope_service_id: string?, suffix: string): ()
        if not api then
            return
        end
        local ok, response = api:rpc {
            SecretList = { project_id = project_id, service_id = scope_service_id },
        }
        if ok and type(response) == "table" and type(response.SecretNames) == "table" then
            for _, name in ipairs(response.SecretNames) do
                if not seen[name] then
                    seen[name] = true
                    table.insert(options, { name = name, label = name .. suffix })
                end
            end
        end
    end
    if service_id ~= "" then
        add(service_id, i18n.tr(" (serviço)"))
    end
    add(nil, i18n.tr(" (projeto)"))
    ctx.new_job_env_secret_options = json.encode(json.array(options))
end

-- Zera o rascunho das variáveis e busca os secrets que o serviço escolhido empresta.
function M.draft_env_start(
    connection: { api_url: string, api_token: string },
    project_id: string,
    service_id: string
): ()
    Draft.reset()
    draft_env_secret_options(connection, project_id, service_id)
end

function M.create(form: any): ()
    local url = form.props.api_url or ""
    if url == "" then
        form.failure = i18n.tr("sem conexão — reabra a janela pelo app")
        return
    end
    local name = Helpers.trim(form.new_name)
    if name == "" then
        form.failure = i18n.tr("informe um nome")
        return
    end
    local config = JobConfig.collect(form)
    if not config then
        return
    end

    form.status_text = i18n.tr("criando…")
    form.busy_save = true
    local save_ok, save_response = Api.new(url, form.props.api_token):rpc_checked {
        JobCreate = {
            project_id = form.props.project_id,
            trigger_service_id = form.props.trigger_service_id,
            name = name,
            description = Helpers.trim(form.summary),
            compose = config.compose,
            git_source = config.git_source,
            main_service = config.main_service,
            env_vars = Draft.vars(),
            env_comments = json.array({}),
            recurrence = config.recurrence,
        },
    }
    form.busy_save = false
    if not save_ok then
        form.status_text = ""
        form.failure = "erro: " .. tostring(save_response)
        return
    end

    -- O app abre a tela do job criado (é lá que ficam variáveis e secrets).
    local job = (type(save_response) == "table" and save_response.Job) or {}
    broadcast("job_created", { id = job.id, name = job.name or name })
    close_window()
end

return M
