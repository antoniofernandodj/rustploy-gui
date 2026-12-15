-- Inicializa uma janela de aplicativo com sessão própria e tela selecionada.
local Stores = require("../scripts/infra/screen_stores")
local State = require("../scripts/infra/state")
local Api = require("../scripts/infra/net/api")
local Nav = require("../scripts/handlers/shell/nav")
local Stream = require("../scripts/handlers/shell/stream")

function on_broadcast(event: string, payload: any): ()
    require("../scripts/infra/pin_trace").log("mini_app_window.vm on_broadcast " .. event)
    if event == "desktop_layout_changed" then
        require("../scripts/domain/desktop_layout").receive(payload)
    elseif
        event == "explorer_layout_changed"
        and Stores.navigation.view == "explorer"
    then
        require("../scripts/handlers/shell/explorer").publish()
    elseif event == "mini_app_close" and type(payload) == "table" then
        -- A barra de tarefas pediu o fechamento desta janela (✕ da pill): só
        -- atende se o pedido é para a janela que este processo carrega. Avisa
        -- de volta (a pill sai) antes de fechar: depois do `close_window` este
        -- processo não broadcasta mais.
        if
            tostring(payload.id or "")
            == tostring(Stores.desktop_window.desktop_window_id or "")
        then
            broadcast(
                "mini_app_closed",
                { id = Stores.desktop_window.desktop_window_id or "" }
            )
            close_window()
        end
    end
end

return {
    store = Stores.of(Stores.desktop_window, Stores.navigation),
    init = function()
        local view = Stores.navigation.view or "running"
        if view == "desktop" then
            view = Stores.desktop_window.desktop_window_view or "running"
        end
        State.api = Api.new(
            Stores.api.api_url or "",
            Stores.credential.api_token or ""
        )
        State.session.connected = true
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
