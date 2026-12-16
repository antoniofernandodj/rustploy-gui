--!strict
--!nolint FunctionUnused
-- handlers/shell/explorer.luau — o Explorador (docs/plano-explorador.md): a
-- árvore à esquerda e, à direita, a pasta, o serviço ou o job em que a aba
-- está. Aqui ficam a navegação, a seleção e a publicação nos stores. A árvore
-- sai de presentation/explorer_tree; as abas, de explorer_tabs; o que os
-- menus e os botões fazem, de explorer_actions e explorer_edit.

local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local Tree = require("../../presentation/explorer_tree")
local InfraStore = require("../../domain/infra_store")
local History = require("history")
local Tabs = require("explorer_tabs")
local Detail = require("explorer_detail")
local Links = require("explorer_links")

local M = {}

local roots: { Tree.Node } = {}
local index: Tree.Index = {}

type Row = { [string]: any }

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

local function sort_rows(rows: { Row }, parent: string): { Row }
    -- A raiz não se ordena: Projetos, Infra e as telas do sistema.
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
        local order = storage.get(order_key(parent))
        local rank: { [string]: number } = {}
        for position, path in
            ipairs(if type(order) == "table" then order else {})
        do
            rank[path] = position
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

-- A barra de status do rodapé: o item escolhido, `worker · serviço · falhou`.
local function status_line(chosen: Tree.Node?, count: number): string
    if count > 1 then
        return string.format(i18n.tr("%d itens escolhidos"), count)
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
local function item_buttons(chosen: Tree.Node?): { [string]: any }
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
            or (
                kind == "job"
                and chosen ~= nil
                and chosen.last_run_id ~= ""
            ),
        explorer_deploy_action = deploy,
        explorer_deploy_label = if deploy == ""
            then ""
            else i18n.t("explorer.menu_" .. deploy),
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
local function new_button(shown: Tree.Node?): { [string]: string }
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
    return { explorer_new_action = action, explorer_new_label = label }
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

local function publish_folder(shown: Tree.Node?): ()
    local rows = rows_at(location())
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
    end
    Stores.explorer.set {
        explorer_rows = json.array(rows),
        explorer_summary = summary(shown, #rows),
        explorer_hint = if #rows == 0 then i18n.tr("Pasta vazia.") else "",
    }
end

local function publish_panel(): ()
    local shown = index[location()]
    local content = Detail.content_of(shown)
    publish_location(shown)
    if content == "folder" then
        publish_folder(shown)
    else
        choose({})
        Stores.explorer.set { explorer_summary = "", explorer_hint = "" }
    end
    local chosen = M.target()
    local count = #selection()
    Stores.explorer.set {
        explorer_status = status_line(chosen, count),
        explorer_status_tone = if chosen and count < 2
            then Tree.tone(chosen)
            else "none",
    }
    Stores.explorer.set(item_buttons(chosen))
    -- A árvore da esquerda: acende o item escolhido na lista, senão o lugar.
    local row = Stores.explorer.explorer_row or ""
    Stores.explorer.set {
        explorer_nodes = json.array(
            Tree.flat(
                roots,
                open_set(),
                if row ~= "" then row else location()
            )
        ),
    }
    publish_tabs()
    require("explorer_edit").publish(chosen)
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

local function go(path: string, row: string?): ()
    Stores.explorer.set {
        explorer_address_editing = false,
        explorer_renaming = "",
        explorer_selected = path,
    }
    choose(if row and row ~= "" then { row } else {})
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
    local snap = State.snap
    roots, index = Tree.build {
        projects = snap and snap.projects,
        services = snap and snap.services,
        jobs = snap and snap.jobs,
        infra = InfraStore.items(),
    }
    Stores.explorer.set {
        -- O default do store não chega ao `splitter` sem um `set`: sem a
        -- chave, os dois painéis repartem a largura ao meio. Regravar o valor
        -- atual mantém a largura que a pessoa arrastou.
        explorer_sizes = Stores.explorer.explorer_sizes or "300 fill",
        explorer_mode = Stores.explorer.explorer_mode or "icons",
        explorer_show_toolbar = Stores.explorer.explorer_show_toolbar,
        explorer_show_status = Stores.explorer.explorer_show_status,
    }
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
        require("../../presentation/infra_view").load()
        M.publish()
    end
end

--- Exibir → Atualizar (F5): busca tudo de novo, inclusive o detalhe aberto.
function M.refresh(): ()
    Detail.remember_tab(M.current())
    Detail.forget()
    if State.api then
        require("../../presentation/infra_view").load()
        require("stream").refresh_now()
    end
    M.publish()
end

-- ── Cliques ──────────────────────────────────────────────────────────────

local function leave_edit(): ()
    Stores.explorer.set { explorer_address_editing = false }
    require("explorer_edit").commit_rename()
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
    opened[path] = if opened[path] then nil else true
    save_open(opened)
    publish_panel()
end

--- Clique numa linha da pasta: só escolhe. `""` desfaz a escolha.
function M.select_row(path: string): ()
    leave_edit()
    choose(if index[path] then { path } else {})
    publish_panel()
end

--- O aperto fora de um controle (o `on_press` das views).
--- `keep` só prende o clique, para ele não chegar ao fundo do diálogo.
function M.press(action: string): ()
    if action == "clear_selection" then
        M.select_row("")
    elseif action == "close_dialog" then
        Stores.explorer.set {
            explorer_address_editing = false,
            explorer_new_project = false,
        }
        if Stores.explorer.explorer_properties ~= "" then
            require("explorer_properties").close()
        end
    end
end

--- Clique no ícone de um item: o primeiro escolhe, o segundo abre.
function M.tile(path: string): ()
    if path ~= "" and Stores.explorer.explorer_row == path then
        M.enter_row(path)
        return
    end
    M.select_row(path)
end

--- Clique no nome de um item: o primeiro escolhe, o segundo renomeia.
function M.name_click(path: string): ()
    if path ~= "" and Stores.explorer.explorer_row == path then
        require("explorer_edit").start_rename(path)
        return
    end
    M.select_row(path)
end

--- Abre um item da pasta: entra na subpasta, no serviço ou no job.
function M.enter_row(path: string): ()
    local node = index[path]
    if not node then
        return
    end
    if node.kind == "system" then
        require("nav").open_view(node.ref)
        return
    end
    M.navigate(path)
end

function M.select_all(): ()
    local paths = {}
    for _, row in ipairs(rows_at(location())) do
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
    for _, row in ipairs(rows_at(location())) do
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

--- Clique fora do campo: volta a ser crachá, sem navegar.
function M.leave_address(): ()
    leave_edit()
    publish_location(M.current())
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
        if require("mini_apps").is_mini_app() then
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
    require("mini_apps").open_explorer(
        if node then node.kind .. "|" .. node.ref .. "|" else ""
    )
end

-- ── Vista e ordem ────────────────────────────────────────────────────────

--- A vista da lista: `icons`, `large` ou `details`.
function M.set_mode(mode: string): ()
    if mode == "icons" or mode == "large" or mode == "details" then
        Stores.explorer.set { explorer_mode = mode }
    end
end

function M.toggle_toolbar(): ()
    Stores.explorer.set {
        explorer_show_toolbar = not Stores.explorer.explorer_show_toolbar,
    }
end

function M.toggle_status(): ()
    Stores.explorer.set {
        explorer_show_status = not Stores.explorer.explorer_show_status,
    }
end

function M.set_sort(mode: string): ()
    if mode == "name" or mode == "modified" or mode == "free" then
        storage.set(sort_mode_key(), mode)
        Stores.explorer.set { explorer_sort_mode = mode }
        publish_panel()
    end
end

--- Muda a posição de um item na pasta, que passa à ordem livre.
function M.move_row(path: string, direction: number): ()
    local node = index[path]
    if not node then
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
function M.receive_layout(payload: any): ()
    if
        type(payload) ~= "table"
        or payload.server ~= tostring(Stores.api.api_url or "")
        or type(payload.order) ~= "table"
    then
        return
    end
    storage.set(order_key(tostring(payload.parent or "")), payload.order)
    publish_panel()
end

-- Voltar (history.luau) de uma tela aberta pelo Explorador: a seleção e os
-- caminhos abertos estão no store; basta voltar à visão e republicar.
History.register("explorer", function(_snapshot: any): ()
    Stores.navigation.set { view = "explorer" }
    Stores.selection_service.set { selected_service = "" }
    M.publish()
end)

Links.register(M.open_ref)

-- Para os testes: o índice da última publicação.
function M.index(): Tree.Index
    return index
end

--- Os menus e os botões da tela (ver explorer_actions.luau).
function M.menu(action: string, path: string): ()
    require("explorer_actions").run(action, path)
end

return M
