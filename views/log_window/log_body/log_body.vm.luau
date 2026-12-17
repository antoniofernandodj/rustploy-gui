--!strict
--!nolint FunctionUnused
-- log_body.vm.luau — o corpo da janela de logs: título, contagem, "Carregar
-- anteriores", ir ao topo/fim, copiar e o textarea. O estado é o store
-- `log_window`, semeado por quem abre a janela.
local Stores = require("../../scripts/infra/screen_stores")
local Helpers = require("../../scripts/support/helpers")

local function log_window()
    return require("../../scripts/handlers/windows/log_window")
end

local function mini_apps()
    return require("../../scripts/handlers/shell/mini_apps")
end

-- O ✕ da pill na barra de tarefas.
function on_broadcast(event: string, payload: unknown): ()
    if event == "mini_app_close" then
        mini_apps().close_if_mine(Helpers.text_field(payload, "id"))
    elseif event == "mini_app_toggle" then
        mini_apps().toggle_if_mine(Helpers.text_field(payload, "id"))
    end
end

-- Roda em todo fechamento: a pill sai da barra de tarefas.
function on_destroy(): ()
    mini_apps().say_goodbye()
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
