--!strict
--!nolint FunctionUnused
-- handlers/shell/explorer.luau — o Explorador (docs/plano-explorador.md): a
-- árvore à esquerda e, à direita, a pasta, o serviço ou o job em que a aba
-- está. Aqui ficam a navegação, a seleção e a publicação nos stores. A árvore
-- sai de presentation/explorer_tree; as abas, de explorer_tabs; o que os
-- menus e os botões fazem, de explorer_actions e explorer_edit.

local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local Helpers = require("../../support/helpers")
local Tree = require("../../presentation/explorer_tree")
local InfraStore = require("../../domain/infra_store")
local RemoteNetwork = require("../../domain/remote_network")
local Search = require("../../presentation/explorer_search")
local Selection = require("../../presentation/explorer_selection")
local Grid = require("../../presentation/grid_layout")
local Tabs = require("explorer_tabs")
local Detail = require("explorer_detail")
local Links = require("explorer_links")
local ExplorerApi = require("explorer_api")
local Actions = require("explorer_actions")
local Edit = require("explorer_edit")
local Group = require("explorer_group")
local Layout = require("explorer_layout")
local Grant = require("explorer_grant")
local Properties = require("explorer_properties")
local Remote = require("explorer_remote")
local MiniApps = require("mini_apps")
local Stream = require("stream")
local Infra = require("../../presentation/infra_view")

local M = {}

local roots: { Tree.Node } = {}
local index: Tree.Index = {}

-- De onde parte um Shift+clique.
local anchor = ""
-- O item que já era o único escolhido quando o mouse desceu nele: só aí o
-- clique abre (ou renomeia). A `surface` escolhe no aperto e o botão de dentro
-- só avisa ao soltar, quando todo item clicado já está escolhido.
local armed = ""

type Row = Tree.FolderRow
-- O que a barra de ferramentas mostra para o item escolhido e a pasta aberta.
type ItemButtons = {
    explorer_can_logs: boolean,
    explorer_deploy_action: string,
    explorer_deploy_label: string,
}
type FolderButtons = {
    explorer_new_action: string,
    explorer_new_label: string,
    explorer_can_new_environment: boolean,
    explorer_can_compare: boolean,
}

-- ── Preferências por servidor ────────────────────────────────────────────

local function server_key(prefix: string): string
    local address = tostring(Stores.api.api_url or "servidor")
    return prefix .. ":" .. (string.gsub(address, "[^%w%-_.]", "_"))
end

local function sort_mode_key(): string
    return server_key("explorer_sort_mode")
end

local function order_key(parent: string): string
    return server_key("explorer_order")
        .. ":"
        .. (string.gsub(parent, "[^%w%-_.]", "_"))
end

-- ── Seleção e pastas abertas ─────────────────────────────────────────────

local function location(): string
    return Stores.explorer.explorer_selected or ""
end

-- ── Preferências de exibição ─────────────────────────────────────────────
--
-- A vista de cada pasta (icons/large/details) fica guardada neste
-- computador, por servidor, porque os caminhos são de um servidor. A pasta
-- que nunca teve vista escolhida abre na última escolhida em qualquer pasta.
-- A barra de ferramentas, a de status e a largura da árvore são do
-- computador: valem para todo servidor.

local VIEW_MODES = { icons = true, large = true, details = true }

local function folder_modes_key(): string
    return server_key("explorer_folder_modes")
end

local function saved_folder_modes(): { [string]: string }
    local modes: { [string]: string } = {}
    for path, mode in Helpers.fields(storage.get(folder_modes_key())) do
        if type(mode) == "string" then
            modes[path] = mode
        end
    end
    return modes
end

local function default_mode(): string
    local saved = storage.get("explorer_view:mode")
    return if type(saved) == "string" and VIEW_MODES[saved]
        then saved
        else "icons"
end

local function mode_for(path: string): string
    local saved = saved_folder_modes()[path]
    return if type(saved) == "string" and VIEW_MODES[saved]
        then saved
        else default_mode()
end

-- A pasta cuja vista já foi aplicada: entrar em outra (navegar, voltar,
-- trocar de aba) troca a vista para a dela.
local mode_location: string? = nil

local function apply_folder_mode(): ()
    local here = location()
    if here == mode_location then
        return
    end
    mode_location = here
    local mode = mode_for(here)
    if Stores.explorer.explorer_mode ~= mode then
        Stores.explorer.set { explorer_mode = mode }
    end
end

local saved_sizes: string? = nil

local function load_view_preferences(): ()
    local toolbar = storage.get("explorer_view:toolbar")
    local status = storage.get("explorer_view:status")
    local sizes = storage.get("explorer_view:sizes")
    Stores.explorer.set {
        explorer_show_toolbar = if type(toolbar) == "boolean"
            then toolbar
            else Stores.explorer.explorer_show_toolbar,
        explorer_show_status = if type(status) == "boolean"
            then status
            else Stores.explorer.explorer_show_status,
        explorer_sizes = if type(sizes) == "string" and sizes ~= ""
            then sizes
            else Stores.explorer.explorer_sizes,
    }
    saved_sizes = if type(sizes) == "string" then sizes else nil
    -- Força reaplicar a vista da pasta com o que está guardado.
    mode_location = nil
end

-- O `splitter` não avisa quando é arrastado: a largura é guardada quando a
-- tela republica (a cada snapshot), e só se mudou. O `storage` lê o arquivo a
-- cada `get`: a última largura gravada fica aqui.
local function remember_sizes(): ()
    local sizes = Stores.explorer.explorer_sizes
    if type(sizes) == "string" and sizes ~= "" and sizes ~= saved_sizes then
        saved_sizes = sizes
        storage.set("explorer_view:sizes", sizes)
    end
end

local function selection(): { string }
    local list = Stores.explorer.explorer_selection
    return if type(list) == "table" then list else {}
end

local function choose(paths: { string }): ()
    Stores.explorer.set {
        explorer_selection = json.array(paths),
        explorer_row = if #paths == 1 then paths[1] else "",
    }
end

local function open_set(): { [string]: boolean }
    local out: { [string]: boolean } = {}
    for _, path in
        ipairs(string.split(Stores.explorer.explorer_open or "", ","))
    do
        if path ~= "" then
            out[path] = true
        end
    end
    return out
end

local function save_open(paths: { [string]: boolean }): ()
    local list = {}
    for path in pairs(paths) do
        if index[path] then
            table.insert(list, path)
        end
    end
    table.sort(list)
    Stores.explorer.set { explorer_open = table.concat(list, ",") }
end

--- O item escolhido: a linha escolhida na pasta, senão o próprio lugar.
function M.target(): Tree.Node?
    local row = Stores.explorer.explorer_row or ""
    if row ~= "" and index[row] then
        return index[row]
    end
    return index[location()]
end

--- O nó onde a aba está (nil na raiz).
function M.current(): Tree.Node?
    return index[location()]
end

--- Os itens escolhidos na pasta.
function M.chosen(): { Tree.Node }
    local out = {}
    for _, path in ipairs(selection()) do
        if index[path] then
            table.insert(out, index[path])
        end
    end
    return out
end

function M.node(path: string): Tree.Node?
    return index[path]
end

function M.find(kind: string, ref: string): Tree.Node?
    return Tree.find(index, kind, ref)
end

-- ── Publicação ───────────────────────────────────────────────────────────

-- A ordem livre: os serviços primeiro, na ordem gravada no servidor (a das
-- linhas, que vêm do snapshot); o resto na ordem guardada neste computador,
-- porque o daemon só ordena serviços.
local function sort_freely(rows: { Row }, parent: string): ()
    local saved = storage.get(order_key(parent))
    local rank: { [string]: number } = {}
    local paths = if type(saved) == "table" then saved else {}
    for position, path in ipairs(paths) do
        rank[path] = position
    end
    for position, row in ipairs(rows) do
        if row.kind == "service" then
            rank[row.id] = position - #rows - 1
        end
    end
    table.sort(rows, function(a, b)
        local left = rank[a.id] or math.huge
        local right = rank[b.id] or math.huge
        if left == right then
            return string.lower(a.name) < string.lower(b.name)
        end
        return left < right
    end)
end

local function sort_rows(rows: { Row }, parent: string): { Row }
    -- A raiz não se ordena: Projetos e Infra.
    if parent == "" then
        return rows
    end
    local mode = Stores.explorer.explorer_sort_mode or "name"
    if mode == "name" then
        table.sort(rows, function(a, b)
            return string.lower(a.name) < string.lower(b.name)
        end)
    elseif mode == "modified" then
        table.sort(rows, function(a, b)
            return (a.modified_at or "") > (b.modified_at or "")
        end)
    elseif mode == "free" then
        sort_freely(rows, parent)
    end
    return rows
end

local function rows_at(path: string): { Row }
    local node = index[path]
    return sort_rows(
        if node then Tree.rows(node) else Tree.rows_of(roots),
        path
    )
end

-- O que a pasta é, no subtítulo: "Projeto de origem · 6 item(ns)".
local function summary(shown: Tree.Node?, count: number): string
    local items = string.format(i18n.tr("%d item(ns)"), count)
    if not shown then
        return items
    end
    local what = if shown.kind == "project"
        then i18n.tr("Projeto de origem")
        else shown.type_label
    if what == "" then
        return items
    end
    return string.upper(string.sub(what, 1, 1))
        .. string.sub(what, 2)
        .. " · "
        .. items
end

-- A barra de status do rodapé: o item escolhido, `worker · serviço · falhou`,
-- ou quantos e de que grupo.
local function status_line(chosen: Tree.Node?, group: { Tree.Node }): string
    if #group > 1 then
        return Group.summary(group)
    end
    if not chosen then
        return ""
    end
    local parts = { chosen.name }
    if chosen.type_label ~= "" then
        table.insert(parts, chosen.type_label)
    end
    local extra = if chosen.status_label ~= ""
        then chosen.status_label
        else chosen.detail
    if extra ~= "" then
        table.insert(parts, extra)
    end
    return table.concat(parts, " · ")
end

-- Os botões do item escolhido: ver logs e fazer deploy num serviço ou job,
-- fazer deploy de tudo num projeto.
local function item_buttons(chosen: Tree.Node?): ItemButtons
    local kind = if chosen then chosen.kind else ""
    local deploy = ""
    if kind == "service" or kind == "infra_item" then
        deploy = "deploy"
    elseif kind == "project" or kind == "environment" then
        deploy = "deploy_all"
    elseif kind == "job" then
        deploy = "run_now"
    end
    return {
        explorer_can_logs = kind == "service"
            or kind == "infra_item"
            or kind == "infra_link"
            or (kind == "job" and chosen ~= nil and chosen.last_run_id ~= ""),
        explorer_deploy_action = deploy,
        explorer_deploy_label = if deploy == ""
            then ""
            else i18n.t("explorer.menu_" .. deploy),
    }
end

-- Os mesmos botões para vários: só o que vale para todos.
local function group_buttons(chosen: { Tree.Node }): ItemButtons
    local action = Selection.main_action(Group.items(chosen))
    return {
        explorer_can_logs = false,
        explorer_deploy_action = action,
        explorer_deploy_label = if action == ""
            then ""
            else Group.label(action, #chosen),
    }
end

local function new_in_category(category: string): string
    if category == "Database" then
        return i18n.tr("Novo banco")
    elseif category == "Broker" then
        return i18n.tr("Novo broker")
    end
    return i18n.tr("Novo storage")
end

-- O botão "novo" da pasta aberta: projeto em Projetos, serviço num projeto, e
-- só o que a categoria suporta dentro da Infra.
local function new_button(shown: Tree.Node?): FolderButtons
    local kind = if shown then shown.kind else ""
    local action = ""
    local label = ""
    if kind == "projects_root" then
        action, label = "new_project", i18n.t("explorer.new_project")
    elseif kind == "project" or kind == "environment" then
        action, label = "new_service", i18n.t("explorer.new_service")
    elseif shown and kind == "infra_category" then
        action = "new_infra"
        label = new_in_category(shown.ref)
    end
    return {
        explorer_new_action = action,
        explorer_new_label = label,
        explorer_can_new_environment = kind == "project",
        explorer_can_compare = kind == "environment",
    }
end

local function publish_tabs(): ()
    local list = json.array({})
    local current = Tabs.current()
    for _, tab in ipairs(Tabs.list()) do
        local path = if tab == current then location() else tab.location
        local node = index[path]
        table.insert(list, {
            id = tab.id,
            title = if node then node.name else "Rustploy",
            icon = Tree.icon(node),
            active = tab == current,
        })
    end
    Stores.explorer.set { explorer_tabs = list }
end

local function publish_location(shown: Tree.Node?): ()
    local tab = Tabs.current()
    Stores.explorer.set {
        explorer_title = if shown then shown.name else "Rustploy",
        explorer_crumb = if shown then Tree.crumb(index, shown.path) else "",
        explorer_location_icon = Tree.icon(shown),
        explorer_can_up = shown ~= nil,
        explorer_can_back = #tab.back > 0,
        explorer_can_forward = #tab.forward > 0,
    }
    -- Não pisa no endereço que está sendo digitado.
    if not Stores.explorer.explorer_address_editing then
        Stores.explorer.set {
            explorer_address = Tree.address(index, location()),
        }
    end
    Stores.explorer.set(new_button(shown))
end

-- As linhas da pasta aberta ou, com o filtro, o que casa com ele nela e nas
-- subpastas.
local function shown_rows(): { Row }
    local term = Helpers.trim(Stores.explorer.explorer_filter)
    if not Stores.explorer.explorer_filtering or term == "" then
        return rows_at(location())
    end
    local folder = index[location()]
    local rows = Tree.rows_of(
        Search.find(if folder then folder.children else roots, term)
    )
    -- Dois itens de subpastas diferentes podem ter o mesmo nome: em vez do
    -- estado, a linha diz onde cada um está.
    for _, row in ipairs(rows) do
        local node = index[row.id]
        local parent = node and index[node.parent]
        if node and parent then
            row.caption = node.type_label .. " · " .. parent.name
            row.short_detail = Tree.crumb(index, parent.path)
        end
    end
    return rows
end

-- A pasta Rede vazia ensina onde cadastrar; um servidor que falhou diz por
-- quê.
local function network_hint(shown: Tree.Node?): string?
    if not shown then
        return nil
    elseif shown.kind == "network_root" then
        return i18n.tr(
            "Nenhum servidor cadastrado. Cadastre outro servidor rustploy "
                .. "em Settings → Servidores."
        )
    elseif shown.kind == "remote_server" then
        local known = RemoteNetwork.contents()[shown.server_ref]
        if known and known.error ~= "" then
            return known.error
        end
        return i18n.tr("Nenhum projeto neste servidor.")
    elseif shown.kind == "remote_infra_item" then
        return i18n.tr(
            "Só leitura: este item se gerencia no servidor dele (a Infra "
                .. "de lá)."
        )
    end
    return nil
end

local function empty_hint(): string
    if
        Stores.explorer.explorer_filtering
        and Stores.explorer.explorer_filter ~= ""
    then
        return i18n.tr("Nada encontrado aqui nem nas subpastas.")
    end
    return network_hint(M.current()) or i18n.tr("Pasta vazia.")
end

-- A célula gravada de cada item, na ordem livre. Sem ela (um item novo, ou a
-- pasta em ordem de nome ou data), a `surface` usa a primeira livre.
local function apply_cells(rows: { Row }): ()
    local is_free = Stores.explorer.explorer_sort_mode == "free"
        and Stores.explorer.explorer_mode ~= "details"
        and not Stores.explorer.explorer_filtering
    if not is_free then
        return
    end
    local cells = Layout.cells(location())
    for _, row in ipairs(rows) do
        local node = index[row.id]
        local cell = node and cells[node.id]
        if cell then
            row.column, row.row = cell.column, cell.row
        end
    end
end

-- Um projeto ou ambiente aberto aceita um item da Infra solto no fundo dele.
local function publish_drop_target(shown: Tree.Node?): ()
    local accepts = shown ~= nil
        and (shown.kind == "project" or shown.kind == "environment")
    Stores.explorer.set {
        explorer_drop_target = if shown and accepts then shown.path else "",
        explorer_drop_accepts = if accepts then "infra_item" else "nothing",
    }
end

local function publish_folder(shown: Tree.Node?): ()
    local rows = shown_rows()
    local visible: { [string]: boolean } = {}
    for _, row in ipairs(rows) do
        visible[row.id] = true
    end
    local kept: { string } = {}
    local is_chosen: { [string]: boolean } = {}
    for _, path in ipairs(selection()) do
        if visible[path] then
            table.insert(kept, path)
            is_chosen[path] = true
        end
    end
    choose(kept)
    for _, row in ipairs(rows) do
        row.selected = is_chosen[row.id] == true
        row.grouped = row.selected and #kept > 1
    end
    apply_cells(rows)
    publish_drop_target(shown)
    local is_large = Stores.explorer.explorer_mode == "large"
    Stores.explorer.set {
        explorer_rows = json.array(rows),
        explorer_cell_width = if is_large then 208 else 156,
        explorer_cell_height = if is_large then 200 else 168,
        explorer_summary = summary(shown, #rows),
        explorer_hint = if #rows == 0 then empty_hint() else "",
    }
end

local function publish_panel(): ()
    apply_folder_mode()
    local shown = index[location()]
    local content = Detail.content_of(shown)
    publish_location(shown)
    if content == "folder" then
        publish_folder(shown)
    else
        choose({})
        Stores.explorer.set {
            explorer_summary = "",
            explorer_hint = "",
        }
        publish_drop_target(nil)
    end
    local chosen = M.target()
    local group = M.chosen()
    local is_group = #group > 1
    local entries = if is_group then Group.entries(group) else {}
    Stores.explorer.set {
        explorer_status = status_line(chosen, group),
        explorer_status_tone = if chosen and not is_group
            then Tree.tone(chosen)
            else "none",
        explorer_group_actions = json.array(entries),
        explorer_group_is_mixed = is_group
            and Selection.group(Group.items(group)) == "mixed",
    }
    Stores.explorer.set(
        if is_group then group_buttons(group) else item_buttons(chosen)
    )
    -- A árvore da esquerda: acende o item escolhido na lista, senão o lugar.
    local row = Stores.explorer.explorer_row or ""
    Stores.explorer.set {
        explorer_nodes = json.array(
            Tree.flat(roots, open_set(), if row ~= "" then row else location())
        ),
    }
    publish_tabs()
    Edit.publish(chosen)
end

-- ── Navegação ────────────────────────────────────────────────────────────

local function exists(path: string): boolean
    return path == "" or index[path] ~= nil
end

-- Um atalho da Infra dentro de um projeto leva ao item original.
local function original(path: string): string
    local node = index[path]
    if node and node.kind == "infra_link" then
        local item = Tree.find(index, "infra_item", node.ref)
        return if item then item.path else path
    end
    return path
end

local function build_tree(): ()
    local snap = State.snap
    roots, index = Tree.build {
        projects = snap and snap.projects,
        services = snap and snap.services,
        jobs = snap and snap.jobs,
        infra = InfraStore.items(),
        network = {
            servers = RemoteNetwork.servers(),
            contents = RemoteNetwork.contents(),
        },
    }
end

-- Abrir um servidor da Rede busca, na primeira vez, o que ele tem: um
-- RemoteRpc por projeto, que não cabe no snapshot. Uma falha vira aviso e a
-- pasta fica vazia (F5 tenta de novo).
local function load_remote(path: string): ()
    local node = index[path]
    if not node or node.kind ~= "remote_server" then
        return
    end
    if RemoteNetwork.is_loaded(node.server_ref) or not State.api then
        return
    end
    local problem = RemoteNetwork.load(node.server_ref)
    if problem then
        toast { message = node.name .. ": " .. problem, kind = "warning" }
    end
    build_tree()
end

local function go(path: string, row: string?): ()
    load_remote(path)
    Stores.explorer.set {
        explorer_address_editing = false,
        explorer_renaming = "",
        explorer_selected = path,
        explorer_filtering = false,
        explorer_filter = "",
    }
    choose(if row and row ~= "" then { row } else {})
    anchor, armed = row or "", ""
    local opened = open_set()
    for _, ancestor in ipairs(Tree.ancestors(path)) do
        opened[ancestor] = true
    end
    if index[path] and index[path].is_folder then
        opened[path] = true
    end
    save_open(opened)
    publish_panel()
    Detail.sync(index[path])
end

--- Leva a aba a um lugar (pasta, serviço ou job), guardando o atual no
--- histórico. `row` é o item que já chega escolhido.
function M.navigate(path: string, row: string?): ()
    local to = original(path)
    if not exists(to) then
        return
    end
    local from = location()
    if to ~= from then
        Tabs.remember(from)
        Tabs.current().detail_tab = ""
    end
    go(to, row)
end

function M.back(): boolean
    Detail.remember_tab(M.current())
    local path = Tabs.back(location(), exists)
    if not path then
        return false
    end
    Tabs.current().detail_tab = ""
    go(path)
    return true
end

function M.forward(): ()
    local path = Tabs.forward(location(), exists)
    if path then
        Tabs.current().detail_tab = ""
        go(path)
    end
end

--- O botão "nível acima": a pasta de cima, com a de onde se veio escolhida.
function M.up(): ()
    local node = M.current()
    if node then
        M.navigate(node.parent, node.path)
    end
end

-- As abas de um projeto ficam no diálogo Propriedades.
local function open_project_tab(node: Tree.Node, tab_name: string): ()
    local is_project = node.kind == "project" or node.kind == "environment"
    if tab_name ~= "" and is_project then
        Properties.open(node)
        Properties.tab(tab_name)
    end
end

--- Abre um objeto do daemon (`kind` + `ref`) na aba atual, na aba interna
--- `tab_name` (ver explorer_links.luau).
function M.open_ref(kind: string, ref: string, tab_name: string?): ()
    local node = Tree.find(index, kind, ref)
    if not node then
        toast {
            message = i18n.tr("Este item não existe mais neste servidor."),
            kind = "warning",
        }
        return
    end
    if node.path ~= location() then
        Tabs.remember(location())
    end
    Tabs.current().detail_tab = tab_name or ""
    if (tab_name or "") ~= "" then
        Detail.forget()
    end
    go(node.path)
    open_project_tab(node, tab_name or "")
end

-- O item pedido por quem abriu a janela, quando ele já chegou do servidor.
local function open_target(): ()
    local wanted = Stores.explorer.explorer_target or ""
    if wanted == "" then
        return
    end
    local parts = string.split(wanted, "|")
    local node = Tree.find(index, parts[1], parts[2] or "")
    if node then
        Stores.explorer.set { explorer_target = "" }
        Tabs.current().detail_tab = parts[3] or ""
        go(node.path)
        open_project_tab(node, parts[3] or "")
    end
end

-- Se o lugar da aba sumiu (o item foi excluído), sobe até a pasta que ainda
-- existe. Sem dados do servidor não dá para saber: fica onde está.
local function leave_missing_location(): ()
    local path = location()
    if exists(path) or not State.snap then
        return
    end
    if string.sub(path, 1, 6) == "infra/" and not InfraStore.is_loaded() then
        return
    end
    local ancestors = Tree.ancestors(path)
    for position = #ancestors, 1, -1 do
        if index[ancestors[position]] then
            Stores.explorer.set { explorer_selected = ancestors[position] }
            return
        end
    end
    Stores.explorer.set { explorer_selected = "" }
end

--- Refaz a árvore a partir do último snapshot e do último InfraList.
function M.publish(): ()
    build_tree()
    Stores.explorer.set {
        -- O default do store não chega ao `splitter` sem um `set`: sem a
        -- chave, os dois painéis repartem a largura ao meio. Regravar o valor
        -- atual mantém a largura que a pessoa arrastou.
        explorer_sizes = Stores.explorer.explorer_sizes or "300 fill",
        explorer_mode = Stores.explorer.explorer_mode or "icons",
        explorer_show_toolbar = Stores.explorer.explorer_show_toolbar,
        explorer_show_status = Stores.explorer.explorer_show_status,
    }
    remember_sizes()
    leave_missing_location()
    publish_panel()
    Detail.sync(M.current())
    open_target()
end

--- Chegaram métricas novas: só o painel de um serviço aberto as mostra.
function M.publish_metrics(): ()
    local node = M.current()
    if Detail.content_of(node) == "service" then
        Detail.sync(node)
    end
end

--- Ao entrar na visão: busca a Infra (não vem no snapshot) e publica.
function M.enter(): ()
    load_view_preferences()
    local saved_mode = storage.get(sort_mode_key())
    if saved_mode == "modified" or saved_mode == "free" then
        Stores.explorer.set { explorer_sort_mode = saved_mode }
    end
    -- Projetos já vem aberto, como o "Este computador" de um explorador.
    if (Stores.explorer.explorer_open or "") == "" then
        Stores.explorer.set { explorer_open = Tree.PROJECTS_PATH }
    end
    M.publish()
    if State.api then
        -- Infra.load republica a tela Infra e enche o InfraStore.
        Infra.load()
        RemoteNetwork.refresh_servers()
        M.publish()
    end
end

--- Exibir → Atualizar (F5): busca tudo de novo, inclusive o detalhe aberto.
function M.refresh(): ()
    Detail.remember_tab(M.current())
    Detail.forget()
    if State.api then
        Infra.load()
        RemoteNetwork.refresh_servers()
        local node = M.current()
        if node and node.server_ref ~= "" then
            RemoteNetwork.load(node.server_ref)
        end
        Stream.refresh_now()
    end
    M.publish()
end

-- ── Cliques ──────────────────────────────────────────────────────────────

local function leave_edit(): ()
    Stores.explorer.set { explorer_address_editing = false }
    Edit.commit_rename()
end

--- Clique num nó da árvore: uma pasta abre; num serviço ou job, o primeiro
--- clique o escolhe na pasta dele e o segundo abre.
function M.select(path: string): ()
    leave_edit()
    local node = index[path]
    if not node then
        return
    end
    if node.is_folder or Stores.explorer.explorer_row == path then
        M.navigate(path)
        return
    end
    M.navigate(node.parent, path)
end

--- A seta de um nó da árvore: abre ou fecha a pasta, sem escolhê-la.
function M.toggle(path: string): ()
    if not index[path] then
        return
    end
    local opened = open_set()
    if opened[path] then
        opened[path] = nil
    else
        load_remote(path)
        opened[path] = true
    end
    save_open(opened)
    publish_panel()
end

--- Clique numa linha da pasta: só escolhe. `""` desfaz a escolha.
function M.select_row(path: string): ()
    leave_edit()
    choose(if index[path] then { path } else {})
    anchor, armed = path, ""
    publish_panel()
end

--- Um gesto na pasta (clique, Ctrl, Shift, laço ou o vazio): a `surface` diz
--- o que foi tocado e a regra diz o que fica escolhido.
function M.select_items(gesture: Selection.Gesture): ()
    local first = gesture.keys[1] or ""
    -- Clicar dentro do campo do nome é mexer no texto, não escolher.
    if first ~= "" and first == Stores.explorer.explorer_renaming then
        return
    end
    leave_edit()
    local before = Stores.explorer.explorer_row
    local paths, next_anchor = Selection.apply(gesture, selection(), anchor)
    choose(paths)
    anchor = next_anchor
    local is_plain = gesture.source == "click"
        and not gesture.ctrl
        and not gesture.shift
    armed = if is_plain and before == first then first else ""
    publish_panel()
end

--- Um item foi solto noutra célula: quem estava ali é empurrado, e a pasta
--- passa à ordem livre.
function M.move_item(move: Grid.Move): ()
    if Stores.explorer.explorer_filtering then
        return
    end
    local blocks: { Grid.Block } = {}
    for _, path in ipairs(move.order) do
        table.insert(blocks, { key = path, width = 1, height = 1 })
    end
    local after = Grid.drop_move(blocks, move)
    local cells: Grid.Positions = {}
    for path, cell in pairs(after) do
        local node = index[path]
        if node then
            cells[node.id] = cell
        end
    end
    Layout.save(location(), cells)
    M.set_sort("free")
end

--- O aperto fora de um controle (o `on_press` das views).
--- `keep` só prende o clique, para ele não chegar ao fundo do diálogo.
function M.press(action: string): ()
    if action == "clear_selection" then
        M.select_row("")
    elseif action == "close_dialog" then
        if Stores.explorer.explorer_dialog_is_busy then
            return
        end
        Grant.close()
        Stores.explorer.set {
            explorer_address_editing = false,
            explorer_new_project = false,
        }
        Stores.project_environments.set { environment_destroy_open = false }
        if Stores.explorer.explorer_properties ~= "" then
            Properties.close()
        end
        if Stores.explorer.explorer_remote_properties ~= "" then
            Remote.close_properties()
        end
        if Stores.explorer.explorer_import then
            Remote.close_import()
        end
    end
end

-- Se este clique é o segundo no item. O primeiro só o escolhe (a `surface` já
-- fez isso, quando há uma) e arma o próximo.
local function is_second_click(path: string): boolean
    if path ~= "" and armed == path then
        armed = ""
        return true
    end
    if Stores.explorer.explorer_row ~= path then
        M.select_row(path)
    end
    armed = path
    return false
end

--- Clique no ícone de um item: o primeiro escolhe, o segundo abre.
function M.tile(path: string): ()
    if is_second_click(path) then
        M.enter_row(path)
    end
end

--- Clique no nome de um item: o primeiro escolhe, o segundo renomeia.
function M.name_click(path: string): ()
    if is_second_click(path) then
        Edit.start_rename(path)
    end
end

--- Abre um item da pasta: entra na subpasta, no serviço ou no job.
function M.enter_row(path: string): ()
    local node = index[path]
    if not node then
        return
    end
    M.navigate(path)
end

function M.select_all(): ()
    local paths = {}
    for _, row in ipairs(shown_rows()) do
        table.insert(paths, row.id)
    end
    choose(paths)
    publish_panel()
end

function M.invert_selection(): ()
    local chosen: { [string]: boolean } = {}
    for _, path in ipairs(selection()) do
        chosen[path] = true
    end
    local paths = {}
    for _, row in ipairs(shown_rows()) do
        if not chosen[row.id] then
            table.insert(paths, row.id)
        end
    end
    choose(paths)
    publish_panel()
end

-- ── Barra de endereço ────────────────────────────────────────────────────

--- Clique no crachá: ele vira um campo com o endereço.
function M.edit_address(): ()
    Stores.explorer.set {
        explorer_address = Tree.address(index, location()),
        explorer_address_editing = true,
    }
end

function M.type_address(text: string): ()
    Stores.explorer.set { explorer_address = text }
end

--- "Ir" (ou Enter): vai ao endereço digitado.
function M.go_to_address(): ()
    local typed = Stores.explorer.explorer_address or ""
    local path = Tree.resolve(roots, typed)
    if not path then
        toast {
            message = i18n.tr("Endereço não encontrado: ") .. typed,
            kind = "warning",
        }
        return
    end
    M.navigate(path)
end

-- ── Filtro da pasta ──────────────────────────────────────────────────────

--- Ctrl+F: mostra o campo que filtra a pasta aberta e as subpastas.
function M.start_filter(): ()
    if Detail.content_of(M.current()) == "folder" then
        Stores.explorer.set {
            explorer_filtering = true,
            explorer_show_toolbar = true,
        }
    end
end

function M.type_filter(text: string): ()
    Stores.explorer.set { explorer_filter = text }
    publish_panel()
end

--- Esc, ou o ✕ do campo: volta a mostrar a pasta inteira.
function M.stop_filter(): ()
    if Stores.explorer.explorer_filtering then
        Stores.explorer.set {
            explorer_filtering = false,
            explorer_filter = "",
        }
        publish_panel()
    end
end

-- ── Abas ─────────────────────────────────────────────────────────────────

local function show_active_tab(): ()
    publish_panel()
    Detail.sync(M.current())
end

--- Uma aba nova, em `path` ou no mesmo lugar da atual.
function M.new_tab(path: string?): ()
    leave_edit()
    Detail.remember_tab(M.current())
    Tabs.open(original(path or location()))
    show_active_tab()
end

function M.switch_tab(id: string): ()
    leave_edit()
    Detail.remember_tab(M.current())
    if Tabs.switch(id) then
        show_active_tab()
    end
end

--- Fechar a última aba fecha a janela do Explorador. Na janela principal (a
--- casca antiga) ela fica: fechar ali encerraria o app.
function M.close_tab(id: string?): ()
    if #Tabs.list() == 1 then
        if MiniApps.is_mini_app() then
            close_window()
        end
        return
    end
    Detail.remember_tab(M.current())
    Tabs.close(if id and id ~= "" then id else Tabs.current().id)
    show_active_tab()
end

function M.new_window(): ()
    local node = M.current()
    MiniApps.open_explorer(
        if node then node.kind .. "|" .. node.ref .. "|" else ""
    )
end

-- ── Vista e ordem ────────────────────────────────────────────────────────

--- A vista da lista: `icons`, `large` ou `details`.
function M.set_mode(mode: string): ()
    if VIEW_MODES[mode] then
        local here = location()
        local modes = saved_folder_modes()
        modes[here] = mode
        storage.set(folder_modes_key(), modes)
        storage.set("explorer_view:mode", mode)
        mode_location = here
        Stores.explorer.set { explorer_mode = mode }
        publish_panel()
    end
end

function M.toggle_toolbar(): ()
    local shown = not Stores.explorer.explorer_show_toolbar
    storage.set("explorer_view:toolbar", shown)
    Stores.explorer.set { explorer_show_toolbar = shown }
end

function M.toggle_status(): ()
    local shown = not Stores.explorer.explorer_show_status
    storage.set("explorer_view:status", shown)
    Stores.explorer.set { explorer_show_status = shown }
end

function M.set_sort(mode: string): ()
    if mode == "name" or mode == "modified" or mode == "free" then
        storage.set(sort_mode_key(), mode)
        Stores.explorer.set { explorer_sort_mode = mode }
        publish_panel()
    end
end

-- Muda a posição de um serviço no projeto dele. A ordem é do servidor: vale
-- em todo computador e na webui.
local function move_service(node: Tree.Node, direction: number): ()
    local api = State.api
    local folder = index[node.parent]
    if not api or not folder then
        return
    end
    local service_ids: { string } = {}
    local from = 0
    for _, child in ipairs(folder.children) do
        if child.kind == "service" then
            table.insert(service_ids, child.ref)
            if child == node then
                from = #service_ids
            end
        end
    end
    M.set_sort("free")
    local to = math.clamp(from + direction, 1, math.max(#service_ids, 1))
    if from == 0 or from == to then
        return
    end
    table.remove(service_ids, from)
    table.insert(service_ids, to, node.ref)
    local _, problem = api:fetch {
        ProjectServicesReorder = {
            project_id = folder.ref,
            service_ids = service_ids,
        },
    }
    if problem then
        toast { message = problem, kind = "error" }
        return
    end
    Stream.refresh_now()
    broadcast("server_changed")
end

--- Muda a posição de um item na pasta, que passa à ordem livre.
function M.move_row(path: string, direction: number): ()
    local node = index[path]
    if not node then
        return
    end
    if node.kind == "service" then
        move_service(node, direction)
        return
    end
    local order: { string } = {}
    local from = 0
    for position, row in ipairs(rows_at(node.parent)) do
        table.insert(order, row.id)
        if row.id == path then
            from = position
        end
    end
    local to = math.clamp(from + direction, 1, math.max(#order, 1))
    if from == 0 or from == to then
        return
    end
    table.insert(order, to, table.remove(order, from) :: string)
    storage.set(order_key(node.parent), order)
    M.set_sort("free")
    broadcast("explorer_layout_changed", {
        server = tostring(Stores.api.api_url or ""),
        parent = node.parent,
        order = order,
    })
end

--- Outra janela mudou a ordem de uma pasta.
function M.receive_layout(payload: unknown): ()
    if Layout.receive(payload) then
        publish_panel()
        return
    end
    local sent = Helpers.fields(payload)
    if
        type(sent.order) ~= "table"
        or sent.server ~= tostring(Stores.api.api_url or "")
    then
        return
    end
    storage.set(order_key(tostring(sent.parent or "")), sent.order)
    publish_panel()
end

Links.register(M.open_ref)
Stream.listen("explorer", {
    snapshot = M.publish,
    metrics = M.publish_metrics,
})

-- Para os testes: o índice da última publicação.
function M.index(): Tree.Index
    return index
end

--- Os menus e os botões da tela (ver explorer_actions.luau).
function M.menu(action: string, path: string): ()
    Actions.run(action, path)
end

ExplorerApi.register(M)

return M
