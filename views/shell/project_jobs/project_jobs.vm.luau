--!strict
-- project_jobs.vm.luau — a aba Jobs do projeto: abre a janela "Novo job".

local Stores = require("../../scripts/infra/screen_stores")
return {
    store = Stores.of(Stores.project_jobs, Stores.project_jobs_shared),
    state = {},
    commands = {
        new_job = function(_vm: ShellProjectJobsVm)
            require("../../scripts/handlers/jobs/jobs").open_new_job_window()
        end,
    },
}
