-- Lançadores da área de trabalho. Cada aplicativo roda em uma janela Glacier
-- própria, com o destino e a sessão conectada semeados na abertura.
local Stores = require("../../scripts/infra/screen_stores")
local Layout = require("../../scripts/handlers/shell/desktop_layout")
local Notifications = require("../../scripts/domain/desktop_notifications")
local MiniApps = require("../../scripts/handlers/shell/mini_apps")
local of = require("../../scripts/infra/screen_stores").of

local function open(view: string, title: string): ()
    MiniApps.open { view = view, title = title }
end

return {
    store = of(
        Stores.shell,
        Stores.monitoring,
        Stores.desktop,
        Stores.deploy_engine_shared_3,
        Stores.deploy_engine,
        Stores.state_git
    ),
    init = function()
        Layout.refresh()
        Layout.load_last_backup()
        Notifications.refresh()
    end,
    state = {},
    commands = {
        -- O gatilho do popover (botão Iniciar) precisa de um `on_click`: sem
        -- ele o iced o trata como desabilitado e o `:hover` nunca acende. A
        -- abertura é do popover (`on_open`); este clique só habilita o botão.
        noop = function() end,
        open_explorer = function()
            MiniApps.open_explorer()
        end,
        open_shortcut = function(_vm: any, kind: string, ref: string)
            MiniApps.open_explorer(kind .. "|" .. ref .. "|")
        end,
        remove_shortcut = function(_vm: any, kind: string, ref: string)
            Layout.remove(kind, ref)
        end,
        move_shortcut = function(
            _vm: any,
            kind: string,
            ref: string,
            direction: number
        )
            Layout.move(kind, ref, direction)
        end,
        set_shortcut_sort = function(_vm: any, mode: string)
            Layout.set_sort(mode)
        end,
        reorder_shortcuts = function(_vm: any, order_json: string?)
            Layout.reorder(order_json or "")
        end,
        -- O ✕ de uma pill da barra de tarefas fecha a janela à distância: a
        -- janela alvo recebe o broadcast e fecha a si mesma. A pill sai daqui
        -- mesmo (a remoção pela resposta da janela é a segunda linha de
        -- defesa, para o caso de a janela não receber o pedido).
        close_mini_app = function(_vm: any, id: string)
            broadcast("mini_app_close", { id = id })
            MiniApps.forget(tostring(id))
        end,
        mark_notification_read = function(_vm: any, id: string)
            Notifications.mark_read(id)
        end,
        open_running = function() open("running", "Em execução") end,
        open_deployments = function() open("deployments", "Deployments") end,
        open_engine = function() open("deploy_engine", "Deploy Engine") end,
        open_monitoring = function() open("monitoring", "Gerenciador de tarefas") end,
        open_jobs = function() open("schedules", "Jobs") end,
        open_ingress = function() open("ingress", "Ingress") end,
        open_runtime = function() open("runtime", "Runtime") end,
        open_volumes = function() open("volumes", "Gerenciador de volumes") end,
        open_infra = function() open("infra", "Infra") end,
        open_settings = function() open("settings", "Configurações") end,
        open_support = function() open("support", "Suporte") end,
        open_widgets = function() open("widgets", "Widgets da área de trabalho") end,
        open_git_settings = function() open("settings", "Sincronização com Git") end,
        disconnect = function()
            require("../../scripts/handlers/shell/connection").disconnect()
        end,
    },
}
