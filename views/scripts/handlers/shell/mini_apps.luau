--!strict
-- handlers/shell/mini_apps.luau — abre os mini-apps da área de trabalho, cada
-- um numa janela Glacier própria. Só a janela principal abre e registra (a
-- barra de tarefas é dela); as outras pedem por broadcast.

local Stores = require("../../infra/screen_stores")
local Layout = require("desktop_layout")
local Util = require("../../presentation/util")

local M = {}

export type Request = {
    view: string,
    title: string,
    -- No que a janela abre: `tipo|id|aba` no Explorador (explorer.luau →
    -- open_target), a aba em Configurações, o ambiente em Comparar.
    target: string?,
}

-- Ícone da pill na barra de tarefas para cada aplicativo.
local ICONS: { [string]: string } = {
    explorer = "assets/icons/ex-folder-open.svg",
    running = "assets/icons/ex-activity.svg",
    deployments = "assets/icons/rocket.svg",
    deploy_engine = "assets/icons/ex-layers.svg",
    monitoring = "assets/icons/chart.svg",
    schedules = "assets/icons/ex-clock.svg",
    ingress = "assets/icons/ex-globe.svg",
    runtime = "assets/icons/terminal.svg",
    volumes = "assets/icons/ex-hard-drive.svg",
    infra = "assets/icons/ex-database.svg",
    dependencies = "assets/icons/ex-network.svg",
    settings = "assets/icons/settings.svg",
    notifications = "assets/icons/ex-bell.svg",
    widgets = "assets/icons/ex-grid.svg",
    support = "assets/icons/ex-link.svg",
    environment_compare = "assets/icons/ex-layers.svg",
    log = "assets/icons/terminal.svg",
}

-- O título da pill de uma janela de logs traz serviço e datas: cortado.
local PILL_TITLE_LIMIT = 28

export type Pill = { id: string, view: string, title: string }
type Window = { id: string, view: string, title: string, icon: string }

local function windows(): { Window }
    local list = Stores.desktop.desktop_windows
    return if type(list) == "table" then list else {}
end

-- O motor supõe uma janela de 1280×800 até o primeiro redimensionamento, e é
-- com essa medida que ele encaixa os menus: a do Explorador nasce assim para o
-- menu de botão direito não passar da borda.
local function window_size(view: string): string
    if view == "widgets" then
        return "600 500"
    elseif view == "explorer" then
        return "1280 800"
    end
    return "1100 740"
end

local function add_pill(pill: Pill): ()
    -- Uma cópia: a lista lida pode ser a tabela padrão do store.
    local list: { Window } = json.array({})
    for _, window in ipairs(windows()) do
        table.insert(list, window)
    end
    table.insert(list, {
        id = pill.id,
        title = pill.title,
        view = pill.view,
        icon = ICONS[pill.view] or "assets/icons/ex-square.svg",
    })
    Stores.desktop.set("desktop_windows", list)
end

local function register_window(view: string, title: string): string
    local sequence = (tonumber(Stores.desktop.desktop_window_seq) or 0) + 1
    local id = view .. "#" .. tostring(sequence)
    Stores.desktop.set("desktop_window_seq", tostring(sequence))
    add_pill { id = id, view = view, title = title }
    return id
end

--- A pill de uma janela que outra abriu sem passar por `open`.
function M.receive_window(pill: Pill): ()
    if pill.id == "" then
        return
    end
    add_pill {
        id = pill.id,
        view = pill.view,
        title = Util.ellipsis(pill.title, PILL_TITLE_LIMIT),
    }
end

--- O ✕ da pill `id`: fecha esta janela se for a dela. Quem avisa a principal é
--- o `on_destroy`.
function M.close_if_mine(id: string): ()
    if id ~= "" and id == Stores.desktop_window.desktop_window_id then
        close_window()
    end
end

--- O clique na pill `id`: minimiza esta janela ou a traz de volta, se for a
--- dela.
function M.toggle_if_mine(id: string): ()
    if id ~= "" and id == Stores.desktop_window.desktop_window_id then
        toggle_minimize_window()
    end
end

--- A pill da janela `id` sai da barra de tarefas.
function M.forget(id: string): ()
    local kept = json.array({})
    for _, window in ipairs(windows()) do
        if tostring(window.id or "") ~= id then
            table.insert(kept, window)
        end
    end
    Stores.desktop.set("desktop_windows", kept)
end

--- A janela deste mini-app está fechando, por qualquer caminho: avisa a
--- principal.
function M.say_goodbye(): ()
    local id = Stores.desktop_window.desktop_window_id or ""
    if id ~= "" then
        broadcast("mini_app_closed", { id = id })
    end
end

--- Se esta janela é a de um mini-app (e não a principal).
function M.is_mini_app(): boolean
    return (Stores.desktop_window.desktop_window_id or "") ~= ""
end

function M.open(request: Request): ()
    if M.is_mini_app() then
        broadcast("mini_app_open", request)
        return
    end
    local view = request.view
    local title = request.title
    -- Fecha o menu Iniciar (vazio é o popover fechado).
    Stores.desktop.set("desktop_start_menu", "")
    open_window {
        component = "mini_" .. view,
        size = window_size(view),
        decorations = false,
        resizable = true,
        title = title,
        data = {
            ["store.desktop_window.desktop_window_view"] = view,
            ["store.desktop_window.desktop_window_title"] = title,
            ["store.desktop_window.desktop_window_id"] = register_window(
                view,
                title
            ),
            -- O `storage` é um arquivo por janela: a nova parte das
            -- preferências desta, não das que gravou na última vez.
            ["store.desktop_window.desktop_window_layout"] = json.encode(
                Layout.payload()
            ),
            ["store.navigation.screen"] = "shell",
            ["store.navigation.view"] = view,
            -- Semeada aqui, a janela já nasce na seção pedida; sem alvo,
            -- nenhuma seção abre até a pessoa escolher.
            ["store.settings.settings_tab"] = if view == "settings"
                then request.target or ""
                else "",
            ["store.notifications.notifications_tab"] = if view
                        == "notifications"
                    and (request.target or "") ~= ""
                then request.target or ""
                else "inbox",
            ["store.explorer.explorer_target"] = request.target or "",
            ["store.desktop_window.desktop_window_target"] = request.target
                or "",
            ["store.api.api_url"] = Stores.api.api_url or "",
            ["store.credential.api_token"] = Stores.credential.api_token or "",
        },
    }
end

export type LogWindow = { title: string, data: { [string]: string | boolean } }

--- Abre uma janela de logs, com pill na barra de tarefas. Qualquer janela
--- pode abrir. Quem registra a pill é quem abre: o motor descarta um
--- `broadcast` feito no init da janela nova.
function M.open_log(request: LogWindow): ()
    local pill: Pill = {
        id = string.format(
            "log#%d-%d",
            math.floor(os.clock() * 1000000),
            math.random(1, 1000000)
        ),
        view = "log",
        title = tostring(
            request.data["store.log_window.log_window_title"] or request.title
        ),
    }
    request.data["store.desktop_window.desktop_window_id"] = pill.id
    open_window {
        component = "log",
        size = "900 560",
        decorations = false,
        resizable = true,
        title = request.title,
        data = request.data,
    }
    if M.is_mini_app() then
        broadcast("mini_app_opened", pill)
    else
        M.receive_window(pill)
    end
end

--- Uma janela nova do Explorador, já no item `target`.
function M.open_explorer(target: string?): ()
    M.open {
        view = "explorer",
        title = i18n.t("desktop.menu_explorer"),
        target = target,
    }
end

return M
