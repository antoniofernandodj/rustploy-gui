--!strict
-- handlers/shell/seeds.luau — o que toda janela publica ao nascer, antes de
-- qualquer dado do servidor. Cada janela tem a própria memória: a principal
-- chama no `init` dela e cada mini-app no dele.

local Stores = require("../../infra/screen_stores")
local Time = require("../../presentation/time")

local M = {}

local INSTALL = "curl -fsSL https://raw.githubusercontent.com/"
    .. "antoniofernandodj/rustploy/main/install.sh | sudo sh"

function M.publish(): ()
    -- Os widgets de aba leem a chave crua: o padrão do store tem de estar
    -- gravado. O spec do serviço vai por prop às abas, que o decodificam.
    Stores.navigation.set("view", Stores.navigation.view)
    Stores.navigation.set("tab", Stores.navigation.tab)
    Stores.general.set("provider_tab", Stores.general.provider_tab)
    Stores.runtime_shared.set("runtime_tab", Stores.runtime_shared.runtime_tab)
    Stores.ingress.set("ingress_tab", Stores.ingress.ingress_tab)
    Stores.deploy_engine.set(
        "deploy_engine_tab",
        Stores.deploy_engine.deploy_engine_tab
    )
    Stores.shell.set("service_spec", Stores.shell.service_spec)
    -- Os dias da semana não dependem de nada carregado.
    Stores.job_form_shared.set("weekdays", Time.weekdays())
    require("../projects/project_databases").seed()
    Stores.selection_project.set {
        selected_project_id = Stores.selection_project.selected_project_id
            or "",
    }
    Stores.selection_service.set {
        selected_service = Stores.selection_service.selected_service or "",
    }
    -- Aba Atualizações: o comando manual; as versões vêm depois.
    Stores.updates_shared.set(
        "update_app_manual_command",
        INSTALL .. " -s -- gui"
    )
    if Stores.updates.update_app_apply_hint == "" then
        Stores.updates.set {
            update_app_apply_hint = i18n.tr(
                "O app baixa a versão nova, pede a senha de administrador do "
                    .. "sistema e a instala; só um pacote assinado pelo "
                    .. "projeto é aceito. Depois ele reabre sozinho."
            ),
        }
    end
    Stores.updates.set { update_install_command = INSTALL }
end

return M
