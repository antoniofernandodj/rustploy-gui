--!strict
--!nolint FunctionUnused
-- handlers/jobs/job_screen.luau — a tela de um job (shell/job.component.gv):
-- nome e descrição editados no lugar, abas Geral, Variáveis, Execuções e
-- Avançado. Ver docs/plano-jobs-como-servicos.md (F3 e F4).

local Screens = require("../../infra/screen_stores")
local M = {}

local typed_name = ""
local typed_description = ""
local Revision = require("../../infra/revision")
local State = require("../../infra/state")
local Stream = require("../shell/stream")
local History = require("../shell/history")
local Helpers = require("../../support/helpers")
local format = require("../../presentation/format")
local Core = require("./job_env_core")
local JobConfig = require("./job_config")

local SAVE_DELAY_MS = 500
local name_timer: any = nil
local description_timer: any = nil

JobConfig.setup(function(): any
    return State.api
end)

function M.load_runs(job_id: string): ()
    local api = State.api
    if not api then
        return
    end
    local ok, response =
        api:rpc { JobRunHistory = { job_id = job_id, limit = 30 } }
    if Screens.selection_job.selected_job ~= job_id then
        return
    end
    Screens.job.job_runs = (ok and response.JobRuns)
            and format.job_runs(response.JobRuns)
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
    local from = Screens.navigation.view or ""
    if from == "project_services" then
        Screens.shell.job_section = "projects"
    elseif from == "service" then
        Screens.shell.job_section = Screens.service_shared.service_is_infra
                and "infra"
            or "projects"
    elseif from ~= "job" then
        Screens.shell.job_section = "schedules"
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
    Screens.selection_job.selected_job = job_id
    Screens.selection_service.selected_service = ""
    Screens.job.job_tab = tab_name
    Screens.job.job_name = job.name
    typed_name = job.name
    Screens.job.job_name_readonly = false
    Screens.job.job_description = job.description or ""
    typed_description = job.description or ""
    Screens.job.job_runs = json.array({})
    Stream.refresh_jobs_summary_local()
    Screens.navigation.view = "job"
    -- Formulário novo a cada abertura (reset_on do job_form).
    Screens.job.job_form_session = (
        tonumber(Screens.job.job_form_session) or 0
    ) + 1
    Core.load()
    if tab_name == "runs" then
        M.load_runs(job_id)
    end
end

function M.open(job_id: string): ()
    show(job_id, "general")
end

function M.back(): ()
    Core.reset_forms()
    if not History.back() then
        Screens.navigation.view = "schedules"
    end
end

History.register("job", function(snapshot: any): ()
    local job_id = tostring(snapshot.selected_job or "")
    if job_id ~= "" and State.jobs_by_id[job_id] then
        show(job_id, tostring(snapshot.job_tab or "general"))
        Screens.shell.job_section = snapshot.job_section
    else
        Screens.navigation.view = "schedules"
    end
end)

local function write_name(): ()
    name_timer = nil
    local api = State.api
    local job_id = Screens.selection_job.selected_job or ""
    local job = State.jobs_by_id[job_id]
    local name = Helpers.trim(typed_name)
    if not api or not job or name == "" or name == job.name then
        return
    end
    local ok, response =
        api:rpc_checked { JobRename = { job_id = job_id, name = name } }
    if ok then
        job.name = name
        Screens.job.job_name = name
        toast {
            message = tostring(i18n.tr("Nome do job salvo")),
            kind = "success",
        }
        Stream.refresh_now()
        return
    end
    -- Daemon anterior ao `JobRename`: o nome volta e fica só leitura.
    if string.find(tostring(response), "unknown variant", 1, true) then
        Screens.job.job_name = job.name
        Screens.job.job_name_readonly = true
        Revision.bump()
    end
    toast { message = tostring(response), kind = "error" }
end

local function write_description(): ()
    description_timer = nil
    local api = State.api
    local job_id = Screens.selection_job.selected_job or ""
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
        Screens.job.job_description = text
        toast {
            message = tostring(i18n.tr("Descrição salva")),
            kind = "success",
        }
        Stream.refresh_now()
    else
        toast { message = tostring(response), kind = "error" }
    end
end

function M.job_name_change(value: string): ()
    typed_name = value
    if name_timer then
        name_timer:cancel()
    end
    name_timer = after(SAVE_DELAY_MS, write_name)
end

function M.job_description_change(value: string): ()
    typed_description = value
    if description_timer then
        description_timer:cancel()
    end
    description_timer = after(SAVE_DELAY_MS, write_description)
end

-- As gravações em si, para os testes (`glacier test` não dispara os `after`).
function M.name_flush(): ()
    write_name()
end

function M.description_flush(): ()
    write_description()
end

return M
