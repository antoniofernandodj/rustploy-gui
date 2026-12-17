--!strict
--!nolint FunctionUnused
-- Inicializa uma janela de aplicativo com sessão própria e tela selecionada.
local Stores = require("../scripts/infra/screen_stores")
local State = require("../scripts/infra/state")
local Api = require("../scripts/infra/net/api")
local Nav = require("../scripts/handlers/shell/nav")
local Seeds = require("../scripts/handlers/shell/seeds")
local Stream = require("../scripts/handlers/shell/stream")
local Layout = require("../scripts/handlers/shell/desktop_layout")

function on_broadcast(event: string, payload: unknown): ()
    require("../scripts/handlers/shell/broadcasts").handle(event, payload)
end

-- Roda em todo fechamento (✕, pill, Alt+F4): a pill sai da barra de tarefas.
function on_destroy(): ()
    require("../scripts/handlers/shell/mini_apps").say_goodbye()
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
        Seeds.publish()
        Stream.open_stream()
        Nav.open_view(view)
        local target = Stores.desktop_window.desktop_window_target or ""
        if view == "settings" and target ~= "" then
            Stores.settings.set("settings_tab", target)
        elseif view == "environment_compare" then
            Stores.selection_project.set("selected_project_id", target)
        end
        -- A janela é isolada e não herda o snapshot do desktop. Busca o estado
        -- atual agora para que Explorador e listas não dependam do primeiro
        -- evento SSE chegar depois da montagem da tela.
        Stream.refresh_now()
        if view == "environment_compare" then
            -- A comparação parte do projeto que veio no snapshot.
            require("../scripts/handlers/projects/environments").load()
        end
    end,
    commands = {
        -- ✕ da janela; o `on_destroy` avisa a área de trabalho.
        close_mini_app = function()
            close_window()
        end,
    },
}
