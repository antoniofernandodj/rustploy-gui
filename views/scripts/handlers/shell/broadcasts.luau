--!strict
-- handlers/shell/broadcasts.luau — o que cada janela faz com as mensagens das
-- outras. O motor chama uma única `on_broadcast` por janela (a última
-- definida vence), então ela é declarada só em app.luau e em
-- mini_app_window.vm.luau, e as duas chamam `handle`.

local Stores = require("../../infra/screen_stores")
local Helpers = require("../../support/helpers")
local Stream = require("stream")
local Layout = require("desktop_layout")
local MiniApps = require("mini_apps")

local M = {}

local field = Helpers.text_field

-- As confirmações só aparecem onde a pessoa está: a janela principal e as do
-- Explorador. As demais só se atualizam.
local function announce(message: string): ()
    if not MiniApps.is_mini_app() or Stores.navigation.view == "explorer" then
        toast { message = message, kind = "success" }
    end
end

local function refresh_infra(): ()
    local view = Stores.navigation.view
    if view == "infra" or view == "explorer" then
        require("../../presentation/infra_view").load()
    end
end

local function refresh_dependencies(): ()
    if Stores.navigation.view == "dependencies" then
        Stores.dependencies.set {
            dependencies_rev = Stores.dependencies.dependencies_rev + 1,
        }
    end
end

local function publish_explorer(): ()
    if Stores.navigation.view == "explorer" then
        require("explorer").publish()
    end
end

local HANDLERS: { [string]: (payload: unknown) -> () } = {
    service_created = function(payload)
        announce(
            i18n.tr('Serviço "')
                .. field(payload, "name")
                .. i18n.tr('" criado')
        )
        refresh_infra()
        refresh_dependencies()
        Stream.refresh_now()
        publish_explorer()
    end,
    infra_mark_failed = function(payload)
        if
            not MiniApps.is_mini_app()
            or Stores.navigation.view == "explorer"
        then
            toast {
                message = i18n.tr(
                    "Serviço criado, mas não entrou na Infra: "
                )
                    .. field(payload, "problem"),
                kind = "error",
            }
        end
    end,
    job_created = function(payload)
        announce(
            i18n.tr('Job "') .. field(payload, "name") .. i18n.tr('" criado')
        )
        Stream.refresh_now()
    end,
    registry_token_created = function(payload)
        announce(
            i18n.tr('Token "') .. field(payload, "name") .. i18n.tr('" criado')
        )
        require("../../presentation/registry_view").refresh_tokens()
    end,
    -- Outra janela mudou algo no servidor: não espera o próximo tick do SSE.
    server_changed = function()
        refresh_infra()
        refresh_dependencies()
        Stream.refresh_now()
        publish_explorer()
    end,
    -- Leram, criaram ou encerraram algo em Notificações, em outra janela.
    notifications_changed = function()
        require("../notifications/notifications").refresh()
    end,
    -- Quem pediu a atualização acompanha; aqui só não se volta ao login.
    daemon_restarting = function()
        require("../settings/daemon_restart").expect()
    end,
    daemon_restarted = function(payload)
        require("../settings/daemon_restart").refresh(
            field(payload, "version")
        )
    end,
    desktop_layout_changed = function(payload)
        Layout.receive(payload)
    end,
    explorer_layout_changed = function(payload)
        if Stores.navigation.view == "explorer" then
            require("explorer").receive_layout(payload)
        end
    end,
    language_changed = function(payload)
        if not MiniApps.is_mini_app() then
            require("../settings/language").remember(field(payload, "locale"))
        end
    end,
    mini_app_open = function(payload)
        if not MiniApps.is_mini_app() and type(payload) == "table" then
            MiniApps.open {
                view = field(payload, "view"),
                title = field(payload, "title"),
                target = field(payload, "target"),
            }
        end
    end,
    mini_app_closed = function(payload)
        if not MiniApps.is_mini_app() then
            MiniApps.forget(field(payload, "id"))
        end
    end,
    mini_app_opened = function(payload)
        if not MiniApps.is_mini_app() then
            MiniApps.receive_window {
                id = field(payload, "id"),
                view = field(payload, "view"),
                title = field(payload, "title"),
            }
        end
    end,
    mini_app_toggle = function(payload)
        MiniApps.toggle_if_mine(field(payload, "id"))
    end,
    mini_app_close = function(payload)
        MiniApps.close_if_mine(field(payload, "id"))
    end,
}

function M.handle(event: string, payload: unknown): ()
    local handler = HANDLERS[event]
    if handler then
        handler(payload)
    end
end

return M
