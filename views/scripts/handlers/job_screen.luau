--!strict
--!nolint FunctionUnused
-- handlers/job_screen.luau — a tela de um job (shell/job.component.gv): nome e
-- descrição editados no lugar, abas Geral, Variáveis, Execuções e Avançado.
-- Ver docs/plano-jobs-como-servicos.md (F3 e F4).

local State = require("../state")
local Stream = require("stream")
local History = require("history")
local Helpers = require("../helpers")
local format = require("../format")
local Core = require("../job_env_core")
require("../job_env_actions")

local SAVE_DELAY_MS = 500
local name_timer: any = nil
local description_timer: any = nil

-- O que a aba Geral mostra; a edição continua na janela de formulário.
local function load_general(job: any): ()
    ctx.job_source_label = job.git_source
            and (tostring(job.git_source.url) .. " @ " .. tostring(
                job.git_source.branch
            ) .. " · " .. tostring(job.git_source.compose_path or ""))
        or ""
    ctx.job_compose_text = job.git_source and "" or (job.compose or "")
    ctx.job_main_service = job.main_service or ""
end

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
    ctx.job_name_readonly = false
    ctx.job_description = job.description or ""
    ctx.job_runs = json.array({})
    load_general(job)
    Stream.refresh_jobs_summary_local()
    ctx.view = "job"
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

-- "$" do card: a tela do job já na aba das variáveis.
function job_env_open(job_id: string): ()
    show(job_id, "env")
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
    else
        ctx.view = "schedules"
    end
end)

local function write_name(): ()
    name_timer = nil
    local api = State.api
    local job_id = ctx.selected_job or ""
    local job = State.jobs_by_id[job_id]
    local name = Helpers.trim(ctx.job_name or "")
    if not api or not job or name == "" or name == job.name then
        return
    end
    local ok, response = api:rpc_checked { JobRename = { job_id = job_id, name = name } }
    if ok then
        job.name = name
        toast { message = tostring(i18n.tr("Nome do job salvo")), kind = "success" }
        Stream.refresh_now()
        return
    end
    -- Daemon anterior ao `JobRename`: o nome volta e fica só leitura.
    if string.find(tostring(response), "unknown variant", 1, true) then
        ctx.job_name = job.name
        ctx.job_name_readonly = true
    end
    toast { message = tostring(response), kind = "error" }
end

local function write_description(): ()
    description_timer = nil
    local api = State.api
    local job_id = ctx.selected_job or ""
    local job = State.jobs_by_id[job_id]
    local text = Helpers.trim(ctx.job_description or "")
    if not api or not job or text == Helpers.trim(job.description or "") then
        return
    end
    local ok, response = api:rpc_checked {
        JobDescriptionSet = { job_id = job_id, description = text },
    }
    if ok then
        job.description = text
        toast { message = tostring(i18n.tr("Descrição salva")), kind = "success" }
        Stream.refresh_now()
    else
        toast { message = tostring(response), kind = "error" }
    end
end

function job_name_change(value: string): ()
    ctx.job_name = value
    if name_timer then
        name_timer:cancel()
    end
    name_timer = after(SAVE_DELAY_MS, write_name)
end

function job_description_change(value: string): ()
    ctx.job_description = value
    if description_timer then
        description_timer:cancel()
    end
    description_timer = after(SAVE_DELAY_MS, write_description)
end

-- As gravações em si, para os testes (`glacier test` não dispara os `after`).
function job_name_flush(): ()
    write_name()
end

function job_description_flush(): ()
    write_description()
end

return M
