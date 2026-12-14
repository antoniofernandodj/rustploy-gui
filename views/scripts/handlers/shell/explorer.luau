--!strict
--!nolint FunctionUnused
-- handlers/shell/explorer.luau — o Explorador (docs/plano-explorador.md,
-- etapa 1): a árvore à esquerda e a lista da pasta escolhida à direita, só
-- para navegar. Abrir um item leva à tela que já existe para ele (projeto,
-- serviço, job, Infra, telas globais). A árvore sai de
-- presentation/explorer_tree; aqui ficam a busca, o estado da seleção e a
-- publicação nos stores.

local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local Tree = require("../../presentation/explorer_tree")
local InfraStore = require("../../domain/infra_store")
local History = require("history")

local M = {}

local roots: { Tree.Node } = {}
local index: Tree.Index = {}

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

-- O que o botão "Abrir" diz para cada tipo de nó.
local function open_label(node: Tree.Node?): string
    if not node then
        return ""
    end
    local kind = node.kind
    if kind == "project" or kind == "environment" then
        return i18n.tr("Abrir projeto")
    elseif
        kind == "service"
        or kind == "infra_item"
        or kind == "infra_link"
    then
        return i18n.tr("Abrir serviço")
    elseif kind == "job" then
        return i18n.tr("Abrir job")
    end
    return i18n.tr("Abrir tela")
end

-- O alvo do "Abrir": a linha escolhida na lista, senão a própria pasta.
local function target(): Tree.Node?
    local row = Stores.explorer.explorer_row or ""
    if row ~= "" and index[row] then
        return index[row]
    end
    return index[Stores.explorer.explorer_selected or ""]
end

local function publish_panel(): ()
    local selected = Stores.explorer.explorer_selected or ""
    local shown = Tree.folder_of(index, selected)
    if not shown then
        Stores.explorer.set {
            explorer_rows = json.array({}),
            explorer_row = "",
            explorer_crumb = "",
            explorer_title = "",
            explorer_hint = i18n.tr(
                "Escolha uma pasta na árvore para ver o que tem dentro."
            ),
            explorer_can_open = false,
            explorer_open_label = "",
        }
        return
    end
    local rows = Tree.rows(shown)
    local hint = ""
    if shown.kind == "system" then
        hint = i18n.tr("Esta pasta abre uma tela do Rustploy.")
    elseif #rows == 0 then
        hint = i18n.tr("Pasta vazia.")
    end
    local row = Stores.explorer.explorer_row or ""
    if row ~= "" and (not index[row] or index[row].parent ~= shown.path) then
        row = ""
    end
    Stores.explorer.set {
        explorer_rows = json.array(rows),
        explorer_row = row,
        explorer_crumb = Tree.crumb(index, shown.path),
        explorer_title = shown.name,
        explorer_hint = hint,
    }
    local chosen = target()
    Stores.explorer.set {
        explorer_can_open = chosen ~= nil,
        explorer_open_label = open_label(chosen),
    }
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
        explorer_tree = json.array(Tree.tree_items(roots)),
    }
    local selected = Stores.explorer.explorer_selected or ""
    if selected ~= "" and not index[selected] then
        Stores.explorer.set { explorer_selected = "", explorer_row = "" }
    end
    publish_panel()
end

--- Ao entrar na visão: busca a Infra (não vem no snapshot) e publica.
function M.enter(): ()
    M.publish()
    if State.api then
        -- Infra.load republica a tela Infra e enche o InfraStore.
        require("../../presentation/infra_view").load()
        M.publish()
    end
end

--- Clique num nó da árvore: mostra a pasta (ou a pasta do arquivo, com ele
--- escolhido na lista) e abre a árvore até ele.
function M.select(path: string): ()
    local node = index[path]
    if not node then
        return
    end
    local opened = open_set()
    for _, ancestor in ipairs(Tree.ancestors(path)) do
        opened[ancestor] = true
    end
    save_open(opened)
    local row = if node.is_folder or node.kind == "system" then "" else path
    Stores.explorer.set { explorer_selected = path, explorer_row = row }
    publish_panel()
end

--- Clique numa linha da lista da direita.
function M.select_row(path: string): ()
    Stores.explorer.set { explorer_row = path }
    publish_panel()
end

--- Entra na pasta de uma linha (o "abrir" de uma pasta dentro da lista).
function M.enter_row(path: string): ()
    local node = index[path]
    if node and (node.is_folder or node.kind == "system") then
        M.select(path)
        return
    end
    M.open(path)
end

--- Abre a tela que já existe para o nó.
function M.open(path: string): ()
    local node = index[path]
    if not node then
        return
    end
    local kind = node.kind
    if kind == "project" or kind == "environment" then
        require("../projects/projects").open_project(node.ref)
    elseif
        kind == "service"
        or kind == "infra_item"
        or kind == "infra_link"
    then
        require("../services/detail/detail").open_service(node.ref)
    elseif kind == "job" then
        require("../jobs/job_screen").open(node.ref)
    elseif kind == "infra_root" or kind == "infra_category" then
        require("nav").open_view("infra")
    elseif kind == "system" then
        require("nav").open_view(node.ref)
    end
end

--- O botão "Abrir" do topo da lista.
function M.open_selected(): ()
    local chosen = target()
    if chosen then
        M.open(chosen.path)
    end
end

-- Voltar (history.luau) de uma tela aberta pelo Explorador: a seleção e os
-- caminhos abertos estão no store; basta voltar à visão e republicar.
History.register("explorer", function(_snapshot: any): ()
    Stores.navigation.set { view = "explorer" }
    Stores.selection_service.set { selected_service = "" }
    M.publish()
end)

-- Para os testes: o índice da última publicação.
function M.index(): Tree.Index
    return index
end

return M
