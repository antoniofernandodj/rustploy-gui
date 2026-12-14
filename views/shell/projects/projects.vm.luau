--!strict
-- projects.vm.luau — os botões da tela; a lógica está nos handlers.

local Stores = require("../../scripts/infra/screen_stores")
local H = {}

-- Abre a janela de cadastro de projeto (motor Glacier próprio, isolado). Passa
-- a conexão atual (api_url/api_token) via `data` para que a janela chame
-- ProjectCreate por conta própria; ao concluir, ela emite broadcast(
-- "project_created"), recebido por `on_broadcast` abaixo. Ver
-- views/new_project_form/new_project_form.screen.gv e o ViewModel
-- components/new_project_fields.
function H.open_new_project_window(): ()
    open_window {
        component = "new_project",
        size = "460 340",
        decorations = false,
        resizable = false, -- diálogo fixo (borderless, sem alças de resize)
        data = {
            ["store.api.api_url"] = Stores.api.api_url or "",
            ["store.credential.api_token"] = Stores.credential.api_token or "",
        },
    }
end

return {
    store = Stores.of(
        Stores.executando_shared,
        Stores.projects,
        Stores.projects_shared
    ),
    state = {},
    commands = {
        open_new_project_window = function(_vm: ShellProjectsVm)
            H.open_new_project_window()
        end,
    },
}
