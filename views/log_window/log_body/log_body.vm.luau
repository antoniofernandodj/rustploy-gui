--!strict
-- log_body.vm.luau — o corpo da janela de logs: título, contagem, "Carregar
-- anteriores", ir ao topo/fim, copiar e o textarea. O estado é o store
-- `log_window`, semeado por quem abre a janela.
local Stores = require("../../scripts/infra/screen_stores")

local function log_window()
    return require("../../scripts/handlers/windows/log_window")
end

return {
    store = Stores.log_window,
    -- Monta o texto com o histórico semeado e liga o SSE ao vivo.
    init = function(_vm: LogWindowLogBodyVm)
        log_window().start()
    end,
    commands = {
        load_older = function(_vm: LogWindowLogBodyVm)
            log_window().load_older()
        end,
        copy_all = function(_vm: LogWindowLogBodyVm)
            log_window().copy_all()
        end,
    },
}
