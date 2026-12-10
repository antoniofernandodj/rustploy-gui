--!strict
-- schedules.vm.luau — a tela global de Jobs: abre a janela "Novo job".

local Screens = require("../../scripts/infra/screen_stores")
return {
    store = Screens.schedules,
    state = {},
    commands = {
        new_job = function(_vm)
            require("../../scripts/handlers/jobs/jobs").open_new_job_window()
        end,
    },
}
