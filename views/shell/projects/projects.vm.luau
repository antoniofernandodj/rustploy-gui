--!strict
-- projects.vm.luau — os botões da tela; a lógica está nos handlers.

local Screens = require("../../scripts/infra/screen_stores")
local H = {}


-- Abre a janela de cadastro de projeto (motor Glacier próprio, isolado). Passa
-- a conexão atual (api_url/api_token) via `data` para que a janela chame
-- ProjectCreate por conta própria; ao concluir, ela emite broadcast(
-- "project_created"), recebido por `on_broadcast` abaixo. Ver
-- views/new_project_form.screen.gv + scripts/new_project_window.luau.
function H.open_new_project_window(): ()
    open_window {
        component = "new_project",
        size = "460 340",
        decorations = false,
        resizable = false, -- diálogo fixo (borderless, sem alças de resize)
        data = {
            api_url = Screens.api.api_url or "",
            ["store.api.api_url"] = Screens.api.api_url or "",
            api_token = Screens.credential.api_token or "",
            ["store.credential.api_token"] = Screens.credential.api_token or "",
        },
    }
end

return {
    store = { Screens.executando_shared, Screens.projects, Screens.projects_shared },
    state = {},
    commands = {
        open_new_project_window = function(_vm)
            H.open_new_project_window()
        end,
    },
}
