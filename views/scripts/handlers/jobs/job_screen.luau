--!strict
--!nolint FunctionUnused
-- handlers/jobs/job_screen.luau — a tela de um job (shell/job.component.gv): nome e
-- descrição editados no lugar, abas Geral, Variáveis, Execuções e Avançado.
-- Ver docs/plano-jobs-como-servicos.md (F3 e F4).

local typed_name = ""
local typed_description = ""
local Revision = require("../../support/revision")
local State = require("../../infra/state")
local Stream = require("../shell/stream")
local History = require("../shell/history")
local Helpers = require("../../support/helpers")
local format = require("../../presentation/format")
local Core = require("../../domain/job_env_core")
local JobConfig = require("../../domain/job_config")
require("./job_env_actions")

local SAVE_DELAY_MS = 500
local name_timer: any = nil
local description_timer: any = nil

JobConfig.setup(function(): any
    return State.api
end)

local function load_runs(job_id: string): ()
    local api = State.api
    if not api then
        return
    end
    local ok, response = api:rpc { JobRunHistory = { job_id = job_id, limit = 30 } }
    if ctx.selected_job ~= job_id then
        return
    end
    ctx.job_runs = (ok and response.JobRuns) and format.job_runs(response.JobRuns)
        or json.array({})
end

local function show(job_id: string, tab_name: string): ()
    local job = State.jobs_by_id[job_id]
    if not job then
        toast {
            message = tostring(
                i18n.tr(
                    "job não encontrado (tela desatualizada — tenta de novo)"
                )
            ),
            kind = "error",
        }
        return
    end
    History.push()
    -- De onde se veio decide o destaque da barra lateral.
    local from = ctx.view or ""
    if from == "project_services" then
        ctx.job_section = "projects"
    elseif from == "service" then
        ctx.job_section = ctx.service_is_infra and "infra" or "projects"
    elseif from ~= "job" then
        ctx.job_section = "schedules"
    end
    Core.setup {
        api = State.api,
        project_id = job.project_id,
        job_id = job_id,
        after_change = function(): ()
            Stream.refresh_now()
        end,
    }
    Core.reset_forms()
    ctx.job_env_job_id = job_id
    ctx.job_env_project_id = job.project_id
    ctx.selected_job = job_id
    ctx.selected_service = ""
    ctx.job_tab = tab_name
    ctx.job_name = job.name
    typed_name = job.name
    ctx.job_name_readonly = false
    ctx.job_description = job.description or ""
    typed_description = job.description or ""
    ctx.job_runs = json.array({})
    Stream.refresh_jobs_summary_local()
    ctx.view = "job"
    -- Formulário novo a cada abertura (reset_on do job_form).
    ctx.job_form_session = (tonumber(ctx.job_form_session) or 0) + 1
    Core.load()
    if tab_name == "runs" then
        load_runs(job_id)
    end
end

local M = {}

function M.open(job_id: string): ()
    show(job_id, "general")
end

function job_open(job_id: string): ()
    M.open(job_id)
end

-- "Salvar" da aba Geral. As variáveis e o liga/desliga vão como estão no
-- daemon agora, para não desfazer o que a aba Variáveis acabou de gravar.
function M.save(config: any): ()
    local api = State.api
    local job_id = ctx.selected_job or ""
    local job = State.jobs_by_id[job_id]
    if not api or not job then
        return
    end
    local list_ok, list_response =
        api:rpc { JobList = { project_id = job.project_id } }
    local current = job
    if list_ok and list_response.Jobs then
        for _, item in ipairs(list_response.Jobs) do
            if item.id == job_id then
                current = item
            end
        end
    end
    local ok, response = api:rpc_checked {
        JobUpdate = {
            id = job_id,
            name = current.name,
            compose = config.compose,
            git_source = config.git_source,
            main_service = config.main_service,
            env_vars = current.env_vars or json.array({}),
            env_comments = current.env_comments or json.array({}),
            enabled = current.enabled ~= false,
            recurrence = config.recurrence,
        },
    }
    if ok then
        toast { message = tostring(i18n.tr("Job salvo")), kind = "success" }
        Stream.refresh_now()
    else
        toast { message = tostring(response), kind = "error" }
    end
end

function job_tab(tab_name: string): ()
    ctx.job_tab = tab_name
    if tab_name == "runs" then
        load_runs(ctx.selected_job or "")
    end
end

function M.back(): ()
    Core.reset_forms()
    if not History.back() then
        ctx.view = "schedules"
    end
end

function job_back(): ()
    M.back()
end

History.register("job", function(snapshot: any): ()
    local job_id = ctx.selected_job or ""
    if job_id ~= "" and State.jobs_by_id[job_id] then
        show(job_id, tostring(snapshot.job_tab or "general"))
        ctx.job_section = snapshot.job_section
    else
        ctx.view = "schedules"
    end
end)

local function write_name(): ()
    name_timer = nil
    local api = State.api
    local job_id = ctx.selected_job or ""
    local job = State.jobs_by_id[job_id]
    local name = Helpers.trim(typed_name)
    if not api or not job or name == "" or name == job.name then
        return
    end
    local ok, response = api:rpc_checked { JobRename = { job_id = job_id, name = name } }
    if ok then
        job.name = name
        ctx.job_name = name
        toast { message = tostring(i18n.tr("Nome do job salvo")), kind = "success" }
        Stream.refresh_now()
        return
    end
    -- Daemon anterior ao `JobRename`: o nome volta e fica só leitura.
    if string.find(tostring(response), "unknown variant", 1, true) then
        ctx.job_name = job.name
        ctx.job_name_readonly = true
        Revision.bump()
    end
    toast { message = tostring(response), kind = "error" }
end

local function write_description(): ()
    description_timer = nil
    local api = State.api
    local job_id = ctx.selected_job or ""
    local job = State.jobs_by_id[job_id]
    local text = Helpers.trim(typed_description)
    if not api or not job or text == Helpers.trim(job.description or "") then
        return
    end
    local ok, response = api:rpc_checked {
        JobDescriptionSet = { job_id = job_id, description = text },
    }
    if ok then
        job.description = text
        ctx.job_description = text
        toast { message = tostring(i18n.tr("Descrição salva")), kind = "success" }
        Stream.refresh_now()
    else
        toast { message = tostring(response), kind = "error" }
    end
end

function job_name_change(value: string): ()
    typed_name = value
    if name_timer then
        name_timer:cancel()
    end
    name_timer = after(SAVE_DELAY_MS, write_name)
end

function job_description_change(value: string): ()
    typed_description = value
    if description_timer then
        description_timer:cancel()
    end
    description_timer = after(SAVE_DELAY_MS, write_description)
end

function M.name_change(value: string): ()
    job_name_change(value)
end

function M.description_change(value: string): ()
    job_description_change(value)
end

-- As gravações em si, para os testes (`glacier test` não dispara os `after`).
function job_name_flush(): ()
    write_name()
end

function job_description_flush(): ()
    write_description()
end

return M
