--!strict
-- handlers/shell/broadcasts.luau — o que cada janela faz com as mensagens das
-- outras. O motor chama uma única `on_broadcast` por janela (a última
-- definida vence), então ela é declarada só em app.luau e em
-- mini_app_window.vm.luau, e as duas chamam `handle`.

local Stores = require("../../infra/screen_stores")
local Stream = require("stream")
local Layout = require("desktop_layout")
local MiniApps = require("mini_apps")

local M = {}

local function field(payload: any, name: string): string
    return if type(payload) == "table" then tostring(payload[name] or "") else ""
end

-- As confirmações só aparecem onde a pessoa está: a janela principal e as do
-- Explorador. As demais só se atualizam.
local function announce(message: string): ()
    if
        not MiniApps.is_mini_app()
        or Stores.navigation.view == "explorer"
    then
        toast { message = message, kind = "success" }
    end
end

local function refresh_infra(): ()
    local view = Stores.navigation.view
    if view == "infra" or view == "explorer" then
        require("../../presentation/infra_view").load()
    end
end

local function publish_explorer(): ()
    if Stores.navigation.view == "explorer" then
        require("explorer").publish()
    end
end

local function job_created(payload: any): ()
    local job_id = field(payload, "id")
    -- A tela do job só existe na casca antiga; na área de trabalho e no
    -- Explorador o item novo aparece na pasta.
    local view = Stores.navigation.view
    if job_id ~= "" and view ~= "desktop" and view ~= "explorer" then
        require("../jobs/job_screen").open(job_id)
    end
end

local HANDLERS: { [string]: (payload: any) -> () } = {
    project_created = function(payload)
        announce(
            i18n.tr("Projeto \"")
                .. field(payload, "name")
                .. i18n.tr("\" criado")
        )
        Stream.refresh_now()
    end,
    services_reordered = function()
        announce(i18n.tr("Serviços reordenados"))
        Stream.refresh_now()
    end,
    service_created = function(payload)
        announce(
            i18n.tr("Serviço \"")
                .. field(payload, "name")
                .. i18n.tr("\" criado")
        )
        refresh_infra()
        Stream.refresh_now()
        publish_explorer()
    end,
    infra_mark_failed = function(payload)
        if
            not MiniApps.is_mini_app()
            or Stores.navigation.view == "explorer"
        then
            toast {
                message = i18n.tr("Serviço criado, mas não entrou na Infra: ")
                    .. field(payload, "problem"),
                kind = "error",
            }
        end
    end,
    job_created = function(payload)
        announce(
            i18n.tr("Job \"") .. field(payload, "name") .. i18n.tr("\" criado")
        )
        Stream.refresh_now()
        job_created(payload)
    end,
    registry_token_created = function(payload)
        announce(
            i18n.tr("Token \"")
                .. field(payload, "name")
                .. i18n.tr("\" criado")
        )
        require("../../presentation/registry_view").refresh_tokens()
    end,
    -- Outra janela mudou algo no servidor: não espera o próximo tick do SSE.
    server_changed = function()
        refresh_infra()
        Stream.refresh_now()
        publish_explorer()
    end,
    desktop_layout_changed = function(payload)
        Layout.receive(payload)
    end,
    explorer_layout_changed = function(payload)
        if Stores.navigation.view == "explorer" then
            require("explorer").receive_layout(payload)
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
    mini_app_alive = function(payload)
        if not MiniApps.is_mini_app() then
            MiniApps.heard {
                id = field(payload, "id"),
                view = field(payload, "view"),
                title = field(payload, "title"),
            }
        end
    end,
    mini_app_closed = function(payload)
        if not MiniApps.is_mini_app() then
            MiniApps.forget(field(payload, "id"))
        end
    end,
    -- A barra de tarefas pediu o fechamento (✕ da pill): só atende a janela
    -- do pedido, e avisa antes de fechar, porque depois não fala mais.
    mini_app_close = function(payload)
        local id = Stores.desktop_window.desktop_window_id or ""
        if id ~= "" and field(payload, "id") == id then
            broadcast("mini_app_closed", { id = id })
            close_window()
        end
    end,
}

function M.handle(event: string, payload: any): ()
    local handler = HANDLERS[event]
    if handler then
        handler(payload)
    end
end

return M
