--!strict
-- job.vm.luau — a tela de um job: voltar, trocar de aba e as ações do
-- cabeçalho.

local Screens = require("../../scripts/infra/screen_stores")
local H = {}

local function jobs(): any
    return require("../../scripts/handlers/jobs/jobs")
end

local function screen(): any
    return require("../../scripts/handlers/jobs/job_screen")
end

local Mod = require("../../scripts/handlers/jobs/job_screen")

function H.tab(tab_name: string): ()
    Screens.job.job_tab = tab_name
    if tab_name == "runs" then
        Mod.load_runs(Screens.selection_job.selected_job or "")
    end
end

return {
    store = {
        Screens.job,
        Screens.job_env_panel_shared,
        Screens.selection_job,
    },
    state = {},
    commands = {
        back = function(_vm)
            screen().back()
        end,
        tab = function(_vm, tab_name: string)
            H.tab(tab_name)
        end,
        run_now = function(_vm, job_id: string)
            jobs().run_now(job_id)
        end,
        cancel_run = function(_vm, job_run_id: string)
            jobs().run_cancel(job_run_id)
        end,
        toggle = function(_vm, job_id: string)
            jobs().toggle(job_id)
        end,
        warm = function(_vm, job_id: string)
            jobs().warm(job_id)
        end,
        rebuild = function(_vm, job_id: string)
            jobs().rebuild(job_id)
        end,
        delete = function(_vm, job_id: string)
            jobs().delete(job_id)
        end,
        open_logs = function(_vm, job_run_id: string)
            jobs().open_logs_window(job_run_id)
        end,
    },
}
