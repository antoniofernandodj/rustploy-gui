--!strict
-- project_jobs.vm.luau — a aba Jobs do projeto: abre a janela "Novo job".

local Screens = require("../../scripts/infra/screen_stores")
return {
    store = { Screens.project_jobs, Screens.project_jobs_shared },
    state = {},
    commands = {
        new_job = function(_vm)
            require("../../scripts/handlers/jobs/jobs").open_new_job_window()
        end,
    },
}
