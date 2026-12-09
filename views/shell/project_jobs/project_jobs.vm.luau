--!strict
-- project_jobs.vm.luau — a aba Jobs do projeto: abre a janela "Novo job".

return {
    state = {},
    commands = {
        new_job = function(_vm)
            require("../../scripts/handlers/jobs/jobs").open_new_job_window()
        end,
    },
}
