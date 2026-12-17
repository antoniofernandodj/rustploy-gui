--!strict
--!nolint FunctionUnused
-- handlers/jobs/job_screen.luau — a tela de um job
-- (shell/explorer/explorer_job): descrição editada no lugar, abas Geral,
-- Variáveis, Execuções e Avançado. Ver docs/plano-jobs-como-servicos.md (F3 e
-- F4).

local Stores = require("../../infra/screen_stores")
local M = {}

local typed_description = ""
local State = require("../../infra/state")
local Stream = require("../shell/stream")
local ExplorerLinks = require("../shell/explorer_links")
local Helpers = require("../../support/helpers")
local format = require("../../presentation/format")
local Core = require("./job_env_core")

local SAVE_DELAY_MS = 500
local description_timer: any = nil

function M.load_runs(job_id: string): ()
    local api = State.api
    if not api then
        return
    end
    local ok, response =
        api:rpc { JobRunHistory = { job_id = job_id, limit = 30 } }
    if Stores.selection_job.selected_job ~= job_id then
        return
    end
    Stores.job.set {
        job_runs = (ok and response.JobRuns) and format.job_runs(
            response.JobRuns
        ) or json.array({}),
    }
end

--- Carrega o job que o painel do Explorador desenha.
function M.load(job_id: string, tab_name: string): ()
    local job = State.jobs_by_id[job_id]
    if not job then
        return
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
    Stores.selection_job.set("selected_job", job_id)
    Stores.selection_service.set { selected_service = "" }
    Stores.job.set("job_tab", tab_name)
    Stores.job.set("job_name", job.name)
    Stores.job.set {
        job_description = job.description or "",
    }
    typed_description = job.description or ""
    Stores.job.set { job_runs = json.array({}) }
    Stream.refresh_jobs_summary_local()
    -- Formulário novo a cada abertura (reset_on do job_form).
    Stores.job.set(
        "job_form_session",
        (tonumber(Stores.job.job_form_session) or 0) + 1
    )
    Core.load()
    if tab_name == "runs" then
        M.load_runs(job_id)
    end
end

--- Abre um job no Explorador.
function M.open(job_id: string): ()
    ExplorerLinks.open("job", job_id)
end

local function write_description(): ()
    description_timer = nil
    local api = State.api
    local job_id = Stores.selection_job.selected_job or ""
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
        Stores.job.set("job_description", text)
        toast {
            message = tostring(i18n.tr("Descrição salva")),
            kind = "success",
        }
        Stream.refresh_now()
    else
        toast { message = tostring(response), kind = "error" }
    end
end

function M.job_description_change(value: string): ()
    typed_description = value
    if description_timer then
        description_timer:cancel()
    end
    description_timer = after(SAVE_DELAY_MS, write_description)
end

-- A gravação em si, para os testes (`glacier test` não dispara os `after`).
function M.description_flush(): ()
    write_description()
end

return M
