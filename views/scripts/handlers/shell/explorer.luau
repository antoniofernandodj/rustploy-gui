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
local function status_line(chosen: Tree.Node?): string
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

-- As duas ações da barra do topo para o item escolhido: ver logs (serviços e
-- itens da Infra) e fazer deploy (o serviço, ou o projeto inteiro).
local function bar_actions(chosen: Tree.Node?): { [string]: any }
    local kind = if chosen then chosen.kind else ""
    local is_service = kind == "service"
        or kind == "infra_item"
        or kind == "infra_link"
    local deploy = ""
    local deploy_label = ""
    if kind == "service" or kind == "infra_item" then
        deploy = "deploy"
        deploy_label = i18n.t("explorer.menu_deploy")
    elseif kind == "project" or kind == "environment" then
        deploy = "deploy_all"
        deploy_label = i18n.t("explorer.menu_deploy_all")
    end
    return {
        explorer_can_logs = is_service,
        explorer_deploy_action = deploy,
        explorer_deploy_label = deploy_label,
    }
end

local function publish_panel(): ()
    local selected = Stores.explorer.explorer_selected or ""
    local shown = Tree.folder_of(index, selected)
    -- Sem pasta escolhida, a lista mostra a raiz: os projetos, a Infra e as
    -- pastas do sistema, como o "Este computador" de um explorador.
    local rows = if shown then Tree.rows(shown) else Tree.rows_of(roots)
    local hint = ""
    if shown and shown.kind == "system" then
        hint = i18n.tr("Esta pasta abre uma tela do Rustploy.")
    elseif #rows == 0 then
        hint = if shown
            then i18n.tr("Pasta vazia.")
            else i18n.tr(
                "Escolha uma pasta na árvore para ver o que tem dentro."
            )
    end
    local parent = if shown then shown.path else ""
    local row = Stores.explorer.explorer_row or ""
    if row ~= "" and (not index[row] or index[row].parent ~= parent) then
        row = ""
    end
    Stores.explorer.set {
        explorer_rows = json.array(rows),
        explorer_row = row,
        explorer_crumb = if shown then Tree.crumb(index, shown.path) else "",
        explorer_title = if shown then shown.name else "Rustploy",
        explorer_summary = summary(shown, #rows),
        explorer_hint = hint,
        explorer_can_up = shown ~= nil,
    }
    local chosen = target()
    Stores.explorer.set {
        explorer_can_open = chosen ~= nil,
        explorer_open_label = open_label(chosen),
        explorer_status = status_line(chosen),
        -- O item escolhido dentro da pasta, depois do caminho: `loja › worker`.
        explorer_crumb_item = if chosen and row ~= "" then chosen.name else "",
        explorer_status_tone = if chosen then Tree.tone(chosen) else "none",
    }
    Stores.explorer.set(bar_actions(chosen))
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
        -- O default do store não chega ao `splitter` sem um `set`: sem a
        -- chave, os dois painéis repartem a largura ao meio. Regravar o valor
        -- atual mantém a largura que a pessoa arrastou.
        explorer_sizes = Stores.explorer.explorer_sizes or "300 fill",
        explorer_mode = Stores.explorer.explorer_mode or "icons",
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
    if node.is_folder then
        opened[path] = true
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

--- Clique num ícone da vista de ícones: o primeiro escolhe, o segundo no
--- mesmo ícone abre (o duplo clique de um explorador de arquivos).
function M.tile(path: string): ()
    if path ~= "" and Stores.explorer.explorer_row == path then
        M.enter_row(path)
        return
    end
    M.select_row(path)
end

--- O botão "subir uma pasta": a pasta de cima, ou a raiz.
function M.up(): ()
    local shown =
        Tree.folder_of(index, Stores.explorer.explorer_selected or "")
    if not shown then
        return
    end
    if shown.parent ~= "" then
        M.select(shown.parent)
        return
    end
    Stores.explorer.set { explorer_selected = "", explorer_row = shown.path }
    publish_panel()
end

--- A vista da lista: `icons`, `large` ou `details`.
function M.set_mode(mode: string): ()
    if mode == "icons" or mode == "large" or mode == "details" then
        Stores.explorer.set { explorer_mode = mode }
    end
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

-- Recarregar um serviço sem abrir a tela dele (o "Reiniciar" do menu).
local function reload_service(service_id: string): ()
    local api = State.api
    if not api then
        return
    end
    local ok, response =
        api:rpc_checked { ServiceReload = { service_id = service_id } }
    if ok then
        toast { message = tostring(i18n.tr("recarregando…")), kind = "info" }
    else
        toast { message = tostring(response), kind = "error" }
    end
    require("stream").refresh_now()
end

local function open_logs(node: Tree.Node): ()
    require("../services/detail/execution_logs").open_live {
        service_id = node.ref,
        service_name = node.name,
        api_url = tostring(Stores.api.api_url or ""),
        api_token = tostring(Stores.credential.api_token or ""),
    }
end

-- O projeto de uma pasta de projeto ou de ambiente, com o nome que o wizard
-- de serviço mostra no título.
local function new_service_in(node: Tree.Node): ()
    State.session.project_name = node.name
    require("../services/wizard").open_wizard(node.ref, "", false)
end

--- Um item do menu de botão direito da lista: `action` é o que fazer e `path`
--- a linha onde se clicou. Cada ação chama o mesmo handler do botão
--- equivalente nas telas de projeto, serviço e job.
function M.menu(action: string, path: string): ()
    local node = index[path]
    if not node then
        return
    end
    local ref = node.ref
    if action == "open" then
        M.enter_row(path)
    elseif action == "new_service" then
        new_service_in(node)
    elseif action == "deploy_all" then
        require("../projects/projects").deploy_all(ref)
    elseif action == "delete_project" then
        require("../projects/projects").delete_project(ref)
    elseif action == "deploy" then
        require("../services/services").start_deploy(ref)
    elseif action == "reload" then
        reload_service(ref)
    elseif action == "stop" then
        require("../projects/projects").service_stop_id(ref)
    elseif action == "logs" then
        open_logs(node)
    elseif action == "export" then
        require("../services/bundle").open_export_window(ref)
    elseif action == "delete_service" then
        require("../projects/projects").stop_delete_service(ref)
    elseif action == "access" then
        require("../services/detail/detail").open_service(ref, "access")
    elseif action == "run_now" then
        require("../jobs/jobs").run_now(ref)
    elseif action == "toggle_job" then
        require("../jobs/jobs").toggle(ref)
    elseif action == "delete_job" then
        require("../jobs/jobs").delete(ref)
    end
end

--- Os botões "Ver logs" e "Fazer deploy" da barra do topo: a mesma ação do
--- menu de botão direito, sobre o item escolhido.
function M.bar(action: string): ()
    local chosen = target()
    if chosen then
        M.menu(action, chosen.path)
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
