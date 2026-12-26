--!strict
-- Lançadores da área de trabalho. Cada aplicativo roda em uma janela Glacier
-- própria, com o destino e a sessão conectada semeados na abertura.
local Stores = require("../../scripts/infra/screen_stores")
local Layout = require("../../scripts/handlers/shell/desktop_layout")
local Grid = require("../../scripts/presentation/grid_layout")
local Notifications = require("../../scripts/domain/desktop_notifications")
local MiniApps = require("../../scripts/handlers/shell/mini_apps")
local StartMenu = require("../../scripts/handlers/shell/start_menu")
local of = require("../../scripts/infra/screen_stores").of

-- O título da janela que cada notificação abre.
local function title_of(view: string): string
    return if view == "explorer"
        then i18n.t("desktop.menu_explorer")
        elseif view == "notifications" then i18n.t(
            "desktop.menu_notifications"
        )
        else i18n.t("desktop.menu_settings")
end

return {
    store = of(
        Stores.shell,
        Stores.monitoring,
        Stores.desktop,
        Stores.deploy_engine_shared_3,
        Stores.deploy_engine,
        Stores.state_git,
        Stores.state_git_alert,
        Stores.updates_shared_2
    ),
    init = function()
        Layout.refresh()
        Layout.load_last_backup()
        Notifications.refresh()
        StartMenu.publish_apps()
    end,
    state = {},
    commands = {
        -- O gatilho do popover (botão Iniciar) precisa de um `on_click`: sem
        -- ele o iced o trata como desabilitado e o `:hover` nunca acende. A
        -- abertura é do popover (`on_open`); este clique só habilita o botão.
        noop = function() end,
        open_shortcut = function(
            _vm: HomeDesktopVm,
            kind: string,
            ref: string
        )
            MiniApps.open_explorer(kind .. "|" .. ref .. "|")
        end,
        remove_shortcut = function(
            _vm: HomeDesktopVm,
            kind: string,
            ref: string
        )
            Layout.remove(kind, ref)
        end,
        move_shortcut = function(
            _vm: HomeDesktopVm,
            kind: string,
            ref: string,
            direction: number
        )
            Layout.move(kind, ref, direction)
        end,
        set_shortcut_sort = function(_vm: HomeDesktopVm, mode: string)
            Layout.set_sort(mode)
        end,
        move_item = function(_vm: HomeDesktopVm, move: Grid.Move)
            Layout.move_item(move)
        end,
        -- O ✕ de uma pill da barra de tarefas fecha a janela à distância: a
        -- janela alvo recebe o broadcast e fecha a si mesma. A pill sai daqui
        -- mesmo (a remoção pela resposta da janela é a segunda linha de
        -- defesa, para o caso de a janela não receber o pedido).
        toggle_mini_app = function(_vm: HomeDesktopVm, id: string)
            broadcast("mini_app_toggle", { id = id })
        end,
        close_mini_app = function(_vm: HomeDesktopVm, id: string)
            broadcast("mini_app_close", { id = id })
            MiniApps.forget(tostring(id))
        end,
        -- O card: abre a janela do assunto e marca como lida.
        open_notification = function(_vm: HomeDesktopVm, id: string)
            local destination = Notifications.mark_read(id)
            if destination then
                MiniApps.open {
                    view = destination.view,
                    title = title_of(destination.view),
                    target = destination.target,
                }
            end
        end,
        -- A bolinha: só marca como lida.
        mark_notification_read = function(_vm: HomeDesktopVm, id: string)
            Notifications.mark_read(id)
        end,
        mark_all_notifications_read = function()
            Notifications.mark_all_read()
        end,
        open_app = function(_vm: HomeDesktopVm, view: string)
            StartMenu.open_app(view)
        end,
        open_start_menu = function()
            StartMenu.open()
        end,
        close_start_menu = function()
            StartMenu.close()
        end,
        open_git_settings = function()
            MiniApps.open {
                view = "settings",
                title = i18n.tr("Sincronização com Git"),
                target = "gitsync",
            }
        end,
    },
}
