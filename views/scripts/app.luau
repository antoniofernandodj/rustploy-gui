--!strict
--!nolint FunctionUnused
-- app.luau — ponto de entrada do `<script>` de app.gv. Não define nenhuma
-- lógica própria: apenas carrega (via `require`) cada pacote de
-- `handlers/`, para que suas funções globais (referenciadas por
-- on_click/on_change/on_submit nos templates, e pelos callbacks nomeados do
-- sse()) fiquem registradas antes de qualquer ação disparar. Cada handler
-- cuida de UM domínio da UI; o estado mutável compartilhado vive em
-- `state.luau`; utilitários puros em `helpers.luau`/`format.luau` (fachada do
-- pacote `format/`). Ver `state.luau` para a convenção de `require` entre
-- pacotes (nomes nu = irmão no mesmo diretório; `../` = pacote pai).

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
