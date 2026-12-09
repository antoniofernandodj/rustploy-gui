--!strict
-- schedules.vm.luau — a tela global de Jobs: abre a janela "Novo job".

return {
    state = {},
    commands = {
        new_job = function(_vm)
            require("../../scripts/handlers/jobs/jobs").open_new_job_window()
        end,
    },
}
