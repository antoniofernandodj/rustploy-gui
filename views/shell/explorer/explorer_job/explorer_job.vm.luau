--!strict
-- explorer_job.vm.luau — a tela de um job: trocar de aba e as ações do
-- cabeçalho.

local Stores = require("../../../scripts/infra/screen_stores")
local H = {}

local function jobs()
    return require("../../../scripts/handlers/jobs/jobs")
end

local JobScreen = require("../../../scripts/handlers/jobs/job_screen")

function H.tab(tab_name: string): ()
    Stores.job.set("job_tab", tab_name)
    if tab_name == "runs" then
        JobScreen.load_runs(Stores.selection_job.selected_job or "")
    end
end

return {
    store = Stores.of(
        Stores.job,
        Stores.job_env_panel_shared,
        Stores.selection_job
    ),
    state = {},
    commands = {
        tab = function(_vm: ShellExplorerExplorerJobVm, tab_name: string)
            H.tab(tab_name)
        end,
        run_now = function(_vm: ShellExplorerExplorerJobVm, job_id: string)
            jobs().run_now(job_id)
        end,
        cancel_run = function(
            _vm: ShellExplorerExplorerJobVm,
            job_run_id: string
        )
            jobs().run_cancel(job_run_id)
        end,
        toggle = function(_vm: ShellExplorerExplorerJobVm, job_id: string)
            jobs().toggle(job_id)
        end,
        warm = function(_vm: ShellExplorerExplorerJobVm, job_id: string)
            jobs().warm(job_id)
        end,
        rebuild = function(_vm: ShellExplorerExplorerJobVm, job_id: string)
            jobs().rebuild(job_id)
        end,
        delete = function(_vm: ShellExplorerExplorerJobVm, job_id: string)
            jobs().delete(job_id)
        end,
        open_logs = function(
            _vm: ShellExplorerExplorerJobVm,
            job_run_id: string
        )
            jobs().open_logs_window(job_run_id)
        end,
    },
}
