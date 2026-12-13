--!strict
-- log_body.vm.luau — o corpo da janela de logs: título, contagem, "Carregar
-- anteriores", ir ao topo/fim, copiar e o textarea. O estado é o store
-- `log_window`, semeado por quem abre a janela.
local Screens = require("../../scripts/infra/screen_stores")

local function log_window(): any
    return require("../../scripts/handlers/windows/log_window")
end

return {
    store = Screens.log_window,
    commands = {
        load_older = function(_vm)
            log_window().load_older()
        end,
        copy_all = function(_vm)
            log_window().copy_all()
        end,
    },
}
