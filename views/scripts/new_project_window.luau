--!strict
--!nolint FunctionUnused
-- new_project_window.luau — script da JANELA de "Novo projeto", um motor
-- Glacier próprio e ISOLADO do app principal (aberto via open_window). Recebe
-- a conexão (api_url/api_token) semeada no contexto por open_window({ data =
-- ... }); ao criar o projeto emite broadcast("project_created") para a janela
-- principal (recebido por on_broadcast em handlers/projects/projects.luau) e
-- fecha a si mesma.
--
-- require resolve relativo a ESTE arquivo (scripts/): "infra/net/api" e
-- "helpers".

local Screens = require("infra/screen_stores")
function init(): ()
    Screens.new_project_fields.new_project_error = ""
    Screens.new_project_fields.new_project_message = ""
    Screens.new_project_fields.new_project_busy = false
end

-- Botão "Cancelar": fecha ESTA janela (close_window fecha a janela dona deste
-- motor com precisão, sem depender de qual janela está em foco).
function cancel(): ()
    close_window()
end
