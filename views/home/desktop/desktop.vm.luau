-- Lançadores da área de trabalho. Cada aplicativo roda em uma janela Glacier
-- própria, com o destino e a sessão conectada semeados na abertura.
local Stores = require("../../scripts/infra/screen_stores")
local Layout = require("../../scripts/domain/desktop_layout")
local Notifications = require("../../scripts/domain/desktop_notifications")
local of = require("../../scripts/infra/screen_stores").of

-- Ícone da pill na barra de tarefas para cada aplicativo.
local ICONES = {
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

-- Registra a janela na lista que a barra de tarefas mostra como pills. A
-- própria janela avisa o fechamento por `broadcast("mini_app_closed")`, e o
-- `on_broadcast` abaixo a tira da lista. A lista volta do store como TABELA
-- (o app_store desserializa os campos de array) e é gravada como tabela.
local function registra_janela(view: string, title: string): string
    local seq = tonumber(Stores.desktop.desktop_window_seq or "0") + 1
    local id = view .. "#" .. tostring(seq)
    local lista = Stores.desktop.desktop_windows
    if type(lista) ~= "table" then
        lista = {}
    end
    table.insert(lista, {
        id = id,
        title = title,
        view = view,
        icon = ICONES[view] or "assets/icons/ex-square.svg",
    })
    Stores.desktop.set {
        desktop_window_seq = tostring(seq),
        desktop_windows = lista,
    }
    return id
end

local function open(view: string, title: string, explorer_path: string?): ()
    -- O menu que disparou a janela fecha: a chave é a do popover do Iniciar
    -- (`desktop_start_menu`), e vazio é o estado fechado do popover.
    Stores.desktop.set("desktop_start_menu", "")
    local window_id = registra_janela(view, title)
    open_window {
        component = "mini_" .. view,
        size = if view == "widgets" then "600 500" else "1100 740",
        decorations = false,
        resizable = true,
        title = title,
        data = {
            ["store.desktop_window.desktop_window_view"] = view,
            ["store.desktop_window.desktop_window_title"] = title,
            ["store.desktop_window.desktop_window_id"] = window_id,
            ["store.navigation.screen"] = "shell",
            ["store.navigation.view"] = view,
            ["store.settings.settings_tab"] = if view == "settings"
                and title == "Sincronização com Git"
                then "gitsync"
                else "web",
            ["store.explorer.explorer_selected"] = explorer_path or "",
            ["store.api.api_url"] = Stores.api.api_url or "",
            ["store.credential.api_token"] = Stores.credential.api_token or "",
        },
    }
end

-- Broadcasts que esta tela atende. O `desktop_layout_changed` é essencial: o
-- `storage` do glacier é um arquivo POR COMPONENTE, então o pin gravado numa
-- janela (explorador em mini-app) não é visto pelo `init` desta janela — o
-- payload traz o layout inteiro para ser espelhado no storage daqui.
function on_broadcast(event: string, payload: any): ()
    require("../../scripts/infra/pin_trace").log("desktop.vm on_broadcast " .. event)
    if event == "desktop_layout_changed" then
        Layout.receive(payload)
    elseif event == "mini_app_closed" and type(payload) ~= "table" then
        return
    elseif event == "mini_app_closed" then
        local id = tostring(payload.id or "")
        local lista = Stores.desktop.desktop_windows
        if type(lista) ~= "table" then
            lista = {}
        end
        local restante = {}
        for _, j in ipairs(lista) do
            if tostring(j.id or "") ~= id then
                table.insert(restante, j)
            end
        end
        Stores.desktop.set("desktop_windows", restante)
    end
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
        open_explorer = function() open("explorer", "Explorador de arquivos") end,
        open_shortcut = function(_vm: any, path: string)
            open("explorer", "Explorador de arquivos", path)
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
            local lista = Stores.desktop.desktop_windows
            if type(lista) ~= "table" then
                lista = {}
            end
            local restante = {}
            for _, j in ipairs(lista) do
                if tostring(j.id or "") ~= tostring(id) then
                    table.insert(restante, j)
                end
            end
            Stores.desktop.set("desktop_windows", restante)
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
