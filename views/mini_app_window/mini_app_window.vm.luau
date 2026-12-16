-- Inicializa uma janela de aplicativo com sessão própria e tela selecionada.
local Stores = require("../scripts/infra/screen_stores")
local State = require("../scripts/infra/state")
local Api = require("../scripts/infra/net/api")
local Nav = require("../scripts/handlers/shell/nav")
local Stream = require("../scripts/handlers/shell/stream")
local Layout = require("../scripts/handlers/shell/desktop_layout")

function on_broadcast(event: string, payload: any): ()
    require("../scripts/handlers/shell/broadcasts").handle(event, payload)
end

-- Backspace, Alt+← e o botão "voltar" do mouse.
function on_back(): ()
    Nav.on_back()
end

return {
    store = Stores.of(
        Stores.desktop_window,
        Stores.navigation,
        Stores.shell,
        Stores.api
    ),
    init = function()
        require("../scripts/handlers/shell/mini_apps").start_heartbeat()
        local view = Stores.navigation.view or "running"
        if view == "desktop" then
            view = Stores.desktop_window.desktop_window_view or "running"
        end
        State.api = Api.new(
            Stores.api.api_url or "",
            Stores.credential.api_token or ""
        )
        State.session.connected = true
        local ok, layout =
            pcall(json.decode, Stores.desktop_window.desktop_window_layout)
        if ok then
            Layout.receive(layout)
        end
        Stores.navigation.set { screen = "shell", view = view }
        Stream.open_stream()
        Nav.open_view(view)
        if
            view == "settings"
            and Stores.desktop_window.desktop_window_title
                == "Sincronização com Git"
        then
            Stores.settings.set("settings_tab", "gitsync")
        end
        -- A janela é isolada e não herda o snapshot do desktop. Busca o estado
        -- atual agora para que Explorador e listas não dependam do primeiro
        -- evento SSE chegar depois da montagem da tela.
        Stream.refresh_now()
    end,
    commands = {
        -- ✕ da janela: avisa a área de trabalho (a pill sai da barra de
        -- tarefas) e fecha a si mesma.
        close_mini_app = function()
            broadcast(
                "mini_app_closed",
                { id = Stores.desktop_window.desktop_window_id or "" }
            )
            close_window()
        end,
    },
}
