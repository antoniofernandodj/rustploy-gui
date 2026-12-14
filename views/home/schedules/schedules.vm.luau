--!strict
-- schedules.vm.luau — a tela global de Jobs: abre a janela "Novo job".

local Stores = require("../../scripts/infra/screen_stores")
return {
    store = Stores.schedules,
    state = {},
    commands = {
        new_job = function(_vm: HomeSchedulesVm)
            require("../../scripts/handlers/jobs/jobs").open_new_job_window()
        end,
    },
}
