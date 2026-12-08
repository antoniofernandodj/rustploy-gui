--!strict
-- handlers/new_job.luau — "Criar job" da janela "Novo job". Os campos vêm do
-- `vm` (job_form.component.gv); projeto, serviço gatilho e as variáveis
-- digitadas ficam no `ctx` da janela (new_job_window.luau).

local Api = require("../net/api")
local Helpers = require("../helpers")
local JobConfig = require("../job_config")

local M = {}

-- As linhas como o JobCreate as quer (`{ key, value = { Plain } | { Secret }
-- }`); chave vazia sai.
local function env_vars(): any
    local vars = json.array({})
    local ok, rows = Helpers.decode_list(ctx.new_job_env_rows)
    for _, row in ipairs(ok and rows or {}) do
        local key = Helpers.trim(ctx[row.bind_key])
        if key ~= "" then
            table.insert(vars, {
                key = key,
                value = Helpers.is_true(row.is_secret)
                        and { Secret = row.secret }
                    or { Plain = ctx[row.bind_value] or "" },
            })
        end
    end
    return vars
end

function M.create(form: any): ()
    local url = ctx.api_url or ""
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
    local save_ok, save_response = Api.new(url, ctx.api_token):rpc_checked {
        JobCreate = {
            project_id = ctx.new_job_project_id,
            trigger_service_id = ctx.new_job_service_id,
            name = name,
            description = Helpers.trim(form.summary),
            compose = config.compose,
            git_source = config.git_source,
            main_service = config.main_service,
            env_vars = env_vars(),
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
