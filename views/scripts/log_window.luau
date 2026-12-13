--!strict
--!nolint FunctionUnused
-- Script da tela da janela de logs: só o gancho `init`, que o motor chama pelo
-- nome. A lógica mora em handlers/windows/log_window.luau.
local LogWindow = require("handlers/windows/log_window")

function init(): ()
    LogWindow.start()
end
