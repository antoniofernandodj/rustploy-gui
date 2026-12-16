--!strict
-- handlers/shell/mini_apps.luau — abre os mini-apps da área de trabalho, cada
-- um numa janela Glacier própria. Só a janela principal abre e registra (a
-- barra de tarefas é dela); as outras pedem por broadcast.

local Stores = require("../../infra/screen_stores")
local Layout = require("desktop_layout")

local M = {}

export type Request = {
    view: string,
    title: string,
    -- O que o Explorador mostra ao abrir: `tipo|id|aba` (ver
    -- explorer.luau → open_target).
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
    settings = "assets/icons/settings.svg",
    widgets = "assets/icons/ex-grid.svg",
    support = "assets/icons/ex-link.svg",
}

-- Uma janela fechada pelo gerenciador (Alt+F4, Ctrl+F4) não consegue avisar: o
-- motor a descarta antes de entregar o `broadcast` dela. Por isso cada mini-app
-- dá sinal de vida, e a principal esquece quem ficar em silêncio.
-- 400 ms com duas faltas toleradas: a pill some em cerca de 1 s.
local HEARTBEAT_MS = 400
local MISSED_BEATS_LIMIT = 2

local missed_beats: { [string]: number } = {}
local watch_timer: Timer? = nil

export type Pill = { id: string, view: string, title: string }

-- As que saíram da barra só pelo silêncio: se uma der sinal de novo, estava
-- viva (o app é que travou um instante) e a pill volta.
local silenced: { [string]: boolean } = {}

local function windows(): { any }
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
    local list = windows()
    table.insert(list, {
        id = pill.id,
        title = pill.title,
        view = pill.view,
        icon = ICONS[pill.view] or "assets/icons/ex-square.svg",
    })
    Stores.desktop.set("desktop_windows", list)
    if not watch_timer then
        watch_timer = every(HEARTBEAT_MS, function(): ()
            M.check_windows()
        end)
    end
end

local function register_window(view: string, title: string): string
    local sequence = (tonumber(Stores.desktop.desktop_window_seq) or 0) + 1
    local id = view .. "#" .. tostring(sequence)
    Stores.desktop.set("desktop_window_seq", tostring(sequence))
    add_pill { id = id, view = view, title = title }
    return id
end

--- A pill da janela `id` sai da barra de tarefas.
function M.forget(id: string): ()
    missed_beats[id] = nil
    silenced[id] = nil
    local kept = json.array({})
    for _, window in ipairs(windows()) do
        if tostring(window.id or "") ~= id then
            table.insert(kept, window)
        end
    end
    Stores.desktop.set("desktop_windows", kept)
end

--- Uma batida do relógio da principal: esquece as janelas que se calaram.
function M.check_windows(): ()
    local silent = {}
    for _, window in ipairs(windows()) do
        local id = tostring(window.id or "")
        missed_beats[id] = (missed_beats[id] or 0) + 1
        if missed_beats[id] > MISSED_BEATS_LIMIT then
            table.insert(silent, id)
        end
    end
    for _, id in ipairs(silent) do
        M.forget(id)
        silenced[id] = true
    end
    if #windows() == 0 and watch_timer then
        watch_timer:cancel()
        watch_timer = nil
    end
end

--- Uma janela deu sinal de vida.
function M.heard(pill: Pill): ()
    missed_beats[pill.id] = 0
    if silenced[pill.id] then
        silenced[pill.id] = nil
        add_pill(pill)
    end
end

--- Na janela de um mini-app: começa a dar sinal de vida.
function M.start_heartbeat(): ()
    local id = Stores.desktop_window.desktop_window_id or ""
    if id ~= "" then
        every(HEARTBEAT_MS, function(): ()
            broadcast("mini_app_alive", {
                id = id,
                view = Stores.desktop_window.desktop_window_view or "",
                title = Stores.desktop_window.desktop_window_title or "",
            })
        end)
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
            ["store.settings.settings_tab"] = if view == "settings"
                and title == "Sincronização com Git"
                then "gitsync"
                else "web",
            ["store.explorer.explorer_target"] = request.target or "",
            ["store.api.api_url"] = Stores.api.api_url or "",
            ["store.credential.api_token"] = Stores.credential.api_token or "",
        },
    }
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
