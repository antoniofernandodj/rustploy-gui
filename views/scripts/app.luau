--!strict
--!nolint FunctionUnused
-- app.luau — o script da janela principal (main_window.screen.gv), o único
-- script de tela do app: as janelas auxiliares não têm, o init delas é do
-- ViewModel do corpo. Carrega cada pacote de `handlers/` (que registram os
-- ganchos que o motor chama pelo nome, como `on_broadcast`, e os callbacks
-- do sse()) e define `on_back`. Não tem lógica de tela: ela mora nos
-- ViewModels e nos módulos que eles chamam.

require("handlers/shell/connection")
require("handlers/shell/stream")
require("handlers/shell/nav")
require("handlers/services/services")
require("handlers/services/service_description")
require("handlers/projects/projects")
require("handlers/projects/environments")
require("handlers/projects/project_databases")
require("handlers/services/volumes")
require("handlers/projects/secrets")
require("handlers/services/wizard")
require("handlers/settings/settings")
require("handlers/settings/state_git")
require("handlers/services/service_backup")
require("handlers/settings/recover")
require("handlers/settings/recovery_key")
require("handlers/jobs/jobs")
require("handlers/jobs/job_screen")
require("handlers/services/bundle")

-- Ganchos que o motor chama pelo nome global (não por comando de ViewModel).
-- `on_back`: Backspace, Alt+← e o botão "voltar" do mouse, com a pilha de
-- telas do motor vazia (sempre, aqui). Era global em nav.luau até virar
-- `M.on_back`, e o voltar parou em silêncio: o teste de nav.test chama por
-- aqui.
function on_back(): ()
    require("handlers/shell/nav").on_back()
end

-- Mensagens das outras janelas (glacier `broadcast`).
function on_broadcast(event: string, payload: unknown): ()
    require("handlers/shell/broadcasts").handle(event, payload)
end
