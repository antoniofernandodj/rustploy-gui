--!strict
-- presentation/explorer_tree.luau — a árvore do Explorador
-- (docs/plano-explorador.md): projetos como pastas, serviços e jobs como
-- arquivos, os ambientes como subpastas do projeto de origem, a Infra e as
-- telas globais como pastas especiais. Função pura do snapshot e do InfraList:
-- quem busca e publica é handlers/shell/explorer.luau.
--
-- O `treeview` identifica um nó pelo CAMINHO (os ids do topo até ele, unidos
-- por "/"), não pelo id. Por isso cada id leva o tipo na frente ("p:", "s:"…)
-- e nunca tem "/": o caminho é a chave do índice que este módulo devolve.

local Protocol = require("../types/protocol")
local SnapshotTypes = require("../types/snapshot")
local Util = require("./util")
local Jobs = require("./jobs")

local M = {}

export type Kind =
    "projects_root"
    | "project"
    | "environment"
    | "service"
    | "infra_link"
    | "job"
    | "infra_root"
    | "infra_category"
    | "infra_item"
    | "network_root"
    | "remote_server"
    | "remote_project"
    | "remote_service"
    | "remote_infra"
    | "remote_infra_category"
    | "remote_infra_item"

export type Node = {
    id: string,
    path: string,
    parent: string,
    kind: Kind,
    -- O id do objeto no daemon (projeto, serviço, job).
    ref: string,
    name: string,
    -- O glifo do item: vai na frente do rótulo da árvore e no ícone da lista.
    icon: string,
    label: string,
    type_label: string,
    status_label: string,
    status_kind: string,
    detail: string,
    modified_at: string,
    -- A execução mais recente de um job, para abrir o log dela.
    last_run_id: string,
    children: { Node },
    is_folder: boolean,
    -- Um serviço dentro de um ambiente: pode ser levado para a origem.
    in_environment: boolean,
    -- Um nó da pasta Rede: o id do servidor remoto onde o objeto mora.
    server_ref: string,
    -- Um atalho da Infra: se o projeto tem acesso à instância e os recursos
    -- (database, vhost, bucket) que ele tem nela.
    has_access: boolean,
    resources: { Protocol.InfraResource },
}

export type Index = { [string]: Node }

-- O que se sabe de um servidor remoto: os projetos e os serviços de cada um,
-- buscados pelo RemoteRpc quando a pessoa abre o servidor
-- (handlers/network/network.luau).
export type RemoteContents = {
    projects: { Protocol.Project },
    services: { [string]: { Protocol.Service } },
    -- Os itens da Infra de lá (InfraList). Falta quando o servidor é velho.
    infra: { Protocol.InfraItem }?,
    error: string,
}

export type NetworkInput = {
    servers: { Protocol.RemoteServer },
    contents: { [string]: RemoteContents },
}

export type Input = {
    projects: { SnapshotTypes.SnapshotProject }?,
    services: { SnapshotTypes.SnapshotService }?,
    jobs: { Protocol.JobSummary }?,
    infra: { Protocol.InfraItem }?,
    network: NetworkInput?,
}

-- A pasta raiz que reúne os projetos.
M.PROJECTS_PATH = "projects"
-- A pasta da rede entre servidores (docs/plano-rede-entre-servidores.md).
M.NETWORK_PATH = "network"
M.ADDRESS_SCHEME = "rp://"

-- Quanto cabe numa linha da coluna Detalhe e sob um ícone da grade: o motor
-- quebra linha em vez de cortar o texto.
local DETAIL_LIMIT = 44
local NAME_LIMIT = 48
local TILE_LIMIT = 32

local INFRA_CATEGORIES: { { category: string, label: string } } = {
    { category = "Database", label = "infra.databases" },
    { category = "Broker", label = "infra.brokers" },
    { category = "Storage", label = "infra.storages" },
}

local DOTS: { [string]: string } = {
    ok = "🟢",
    bad = "🔴",
    warn = "🟡",
    info = "🔵",
    muted = "⚪",
}

local DATABASE_PRODUCTS: { [string]: boolean } = {
    postgres = true,
    postgresql = true,
    mysql = true,
    mariadb = true,
    mongodb = true,
    mongo = true,
    redis = true,
    rabbitmq = true,
    rustfs = true,
    minio = true,
}

-- O caminho usa "/" entre os ids, e o conjunto de abertos separa caminhos por
-- vírgula, ponto e vírgula ou espaço: nenhum desses pode estar num id.
local function safe(id: string): string
    return (string.gsub(id, "[/,; ]", "_"))
end

local function lower(text: string): string
    return string.lower(text)
end

local function by_name(left: Node, right: Node): boolean
    return lower(left.name) < lower(right.name)
end

local function node(
    parent: Node?,
    id: string,
    kind: Kind,
    ref: string,
    name: string
): Node
    local path = if parent then parent.path .. "/" .. id else id
    return {
        id = id,
        path = path,
        parent = if parent then parent.path else "",
        kind = kind,
        ref = ref,
        name = name,
        icon = "",
        label = name,
        type_label = "",
        status_label = "",
        status_kind = "",
        detail = "",
        modified_at = "",
        last_run_id = "",
        children = {},
        is_folder = false,
        in_environment = false,
        server_ref = "",
        has_access = false,
        resources = {},
    }
end

local function add(parent: Node, child: Node): Node
    table.insert(parent.children, child)
    return child
end

local function folder(child: Node, icon: string): Node
    child.is_folder = true
    child.icon = icon
    child.label = icon .. " " .. child.name
    return child
end

-- O nome com o ícone na frente e o ponto de estado atrás: é o que o
-- `treeview` desenha (ele só mostra o rótulo).
local function file(child: Node, icon: string): Node
    local dot = DOTS[child.status_kind]
    child.icon = icon
    child.label = icon
        .. " "
        .. child.name
        .. (if dot then "  " .. dot else "")
    return child
end

local function service_icon(spec: Protocol.ServiceSpec): string
    local product = lower(spec.product or "")
    return if DATABASE_PRODUCTS[product] then "🛢" else "📄"
end

local function service_type(spec: Protocol.ServiceSpec): string
    local product = spec.product or ""
    if product ~= "" then
        return product
    end
    return i18n.tr("serviço")
end

local function service_detail(spec: Protocol.ServiceSpec): string
    local first = spec.domains and spec.domains[1]
    return if first then first.domain else spec.domain or ""
end

local function fill_service(child: Node, record: Protocol.Service): Node
    child.modified_at = record.updated_at or ""
    local label, _ = Util.status_label_color(record.status)
    child.status_label = label
    child.status_kind = Util.status_kind(record.status)
    child.type_label = service_type(record.spec)
    child.detail = service_detail(record.spec)
    return file(child, service_icon(record.spec))
end

local function fill_job(child: Node, summary: Protocol.JobSummary): Node
    local job = summary.job
    child.modified_at = job.created_at
    child.last_run_id = if summary.last_run then summary.last_run.id else ""
    child.type_label = i18n.tr("job")
    if not job.enabled then
        child.status_label = i18n.tr("pausado")
        child.status_kind = "muted"
    elseif summary.last_run then
        local label, kind = Jobs.run_status(summary.last_run)
        child.status_label = label
        child.status_kind = kind
    else
        child.status_label = i18n.tr("nunca rodou")
        child.status_kind = "muted"
    end
    child.detail = if job.recurrence
        then Jobs.recurrence_label(job.recurrence)
        else i18n.tr("manual")
    return file(child, "⏱")
end

-- Os projetos com quem cada item da Infra divide acesso: os da lista de acesso
-- e os donos de um recurso (database, vhost, bucket) criado nele.
local function infra_projects(item: Protocol.InfraItem): { [string]: boolean }
    local out: { [string]: boolean } = {}
    for _, project_id in ipairs(item.project_ids or {}) do
        out[project_id] = true
    end
    for _, resource in ipairs(item.resources or {}) do
        out[resource.project_id] = true
    end
    return out
end

-- O que o atalho diz na pasta: os recursos do projeto, senão de onde ele vem.
local function link_detail(resources: { Protocol.InfraResource }): string
    if #resources == 0 then
        return i18n.tr("da Infra")
    end
    local names = {}
    for _, resource in ipairs(resources) do
        table.insert(names, resource.name)
    end
    table.sort(names)
    return table.concat(names, ", ")
end

-- O estado da última verificação de um servidor remoto: (rótulo, tom).
local REMOTE_STATUS: { [string]: { string } } = {
    Reachable = { "conectado", "ok" },
    Unreachable = { "sem resposta", "bad" },
    Unauthorized = { "token recusado", "bad" },
    Unsupported = { "versão sem rede de servidores", "warn" },
}

function M.remote_status(server: Protocol.RemoteServer): (string, string)
    local entry = REMOTE_STATUS[server.last_status or ""]
    if not entry then
        return i18n.tr("não verificado"), "muted"
    end
    return i18n.tr(entry[1]), entry[2]
end

-- Cópia rasa de uma lista. `table.clone` recusa as que vêm do `json.decode`
-- (metatable protegida), que é como os dados do daemon chegam.
local function copy<T>(list: { T }): { T }
    local out = {}
    for _, item in ipairs(list) do
        table.insert(out, item)
    end
    return out
end

local function fill_remote_project(
    project_node: Node,
    project: Protocol.Project,
    services: { Protocol.Service }
): ()
    table.sort(services, function(left, right)
        return lower(left.spec.name) < lower(right.spec.name)
    end)
    for _, record in ipairs(services) do
        local child = add(
            project_node,
            node(
                project_node,
                "rs:" .. safe(record.id),
                "remote_service",
                record.id,
                record.spec.name
            )
        )
        child.server_ref = project_node.server_ref
        fill_service(child, record)
    end
    project_node.detail =
        string.format(i18n.tr("%d item(ns)"), #project_node.children)
end

--- O projeto que hospeda a Infra de um servidor: o marcado `infra_host` ou, em
--- servidor antigo (o "Infra" do Chiquitos), o que só tem itens da Infra.
--- Com qualquer outro serviço, continua à vista: não se esconde trabalho de
--- ninguém.
function M.is_infra_host(
    project: Protocol.Project,
    services: { [string]: { Protocol.Service } }
): boolean
    if project.infra_host then
        return true
    end
    local listed = services[project.id] or {}
    if #listed == 0 then
        return false
    end
    for _, record in ipairs(listed) do
        local shared = record.spec.shared
        if not (shared ~= nil and shared.infra == true) then
            return false
        end
    end
    return true
end

-- A Infra de um servidor remoto, como a daqui: uma pasta do sistema com uma
-- subpasta por categoria. Só leitura (o item se gerencia no servidor dele).
local function fill_remote_infra(
    server_node: Node,
    items_of_server: { Protocol.InfraItem }
): ()
    local infra_node = folder(
        add(
            server_node,
            node(
                server_node,
                "ri:" .. safe(server_node.server_ref),
                "remote_infra",
                "infra",
                "Infra"
            )
        ),
        "🗄"
    )
    infra_node.server_ref = server_node.server_ref
    infra_node.type_label = i18n.tr("pasta do sistema")
    local total = 0
    for _, category in ipairs(INFRA_CATEGORIES) do
        local items: { Protocol.InfraItem } = {}
        for _, item in ipairs(items_of_server) do
            if item.category == category.category then
                table.insert(items, item)
            end
        end
        table.sort(items, function(left, right)
            return lower(left.name) < lower(right.name)
        end)
        local category_node = folder(
            add(
                infra_node,
                node(
                    infra_node,
                    "ric:"
                        .. safe(server_node.server_ref)
                        .. ":"
                        .. category.category,
                    "remote_infra_category",
                    category.category,
                    i18n.t(category.label)
                )
            ),
            "📁"
        )
        category_node.server_ref = server_node.server_ref
        category_node.type_label = i18n.tr("categoria")
        category_node.detail = string.format(i18n.tr("%d item(ns)"), #items)
        for _, item in ipairs(items) do
            local child = add(
                category_node,
                node(
                    category_node,
                    "rii:" .. safe(item.service_id),
                    "remote_infra_item",
                    item.service_id,
                    item.name
                )
            )
            child.server_ref = server_node.server_ref
            child.type_label = item.product
            child.status_kind = Util.status_kind(item.status)
            child.status_label = (Util.status_label_color(item.status))
            file(
                child,
                if category.category == "Storage" then "🪣" else "🛢"
            )
            total += 1
        end
    end
    infra_node.detail = string.format(i18n.tr("%d item(ns)"), total)
end

-- A pasta Rede: um servidor remoto por subpasta e, depois de aberto, os
-- projetos e serviços dele. Só leitura: mudar algo lá é ação explícita.
local function network_root(network: NetworkInput?): Node
    local root = folder(
        node(nil, M.NETWORK_PATH, "network_root", "network", i18n.tr("Rede")),
        "🌐"
    )
    root.type_label = i18n.tr("pasta do sistema")
    local servers: { Protocol.RemoteServer } = if network
        then copy(network.servers)
        else {}
    table.sort(servers, function(left, right)
        return lower(left.name) < lower(right.name)
    end)
    for _, server in ipairs(servers) do
        local server_node = add(
            root,
            node(
                root,
                "r:" .. safe(server.id),
                "remote_server",
                server.id,
                server.name
            )
        )
        server_node.server_ref = server.id
        server_node.type_label = i18n.tr("servidor")
        server_node.status_label, server_node.status_kind =
            M.remote_status(server)
        server_node.detail = server.address
        folder(server_node, "🖥")
        local contents = network and network.contents[server.id]
        if contents then
            local projects = {}
            for _, project in ipairs(contents.projects) do
                -- O hospedeiro da Infra de lá não é projeto de ninguém: vira
                -- a pasta Infra, como aqui.
                if not M.is_infra_host(project, contents.services) then
                    table.insert(projects, project)
                end
            end
            table.sort(projects, function(left, right)
                return lower(left.name) < lower(right.name)
            end)
            for _, project in ipairs(projects) do
                local project_node = folder(
                    add(
                        server_node,
                        node(
                            server_node,
                            "rp:" .. safe(project.id),
                            "remote_project",
                            project.id,
                            project.name
                        )
                    ),
                    "📁"
                )
                project_node.server_ref = server.id
                project_node.type_label = i18n.tr("projeto")
                fill_remote_project(
                    project_node,
                    project,
                    copy(contents.services[project.id] or {})
                )
            end
            if contents.infra then
                fill_remote_infra(server_node, contents.infra)
            end
        end
    end
    root.detail = string.format(i18n.tr("%d item(ns)"), #servers)
    return root
end

--- Monta a árvore. Devolve as raízes (na ordem da tela) e o índice por
--- caminho.
function M.build(input: Input): ({ Node }, Index)
    local projects = input.projects or {}
    local services = input.services or {}
    local jobs = input.jobs or {}
    local infra = input.infra or {}

    local roots: { Node } = {}
    local projects_root = folder(
        node(
            nil,
            M.PROJECTS_PATH,
            "projects_root",
            "projects",
            i18n.tr("Projetos")
        ),
        "📁"
    )
    projects_root.type_label = i18n.tr("pasta do sistema")
    table.insert(roots, projects_root)
    local by_project: { [string]: Node } = {}
    local infra_host: { [string]: boolean } = {}

    -- Origens primeiro; os ambientes entram depois, sob a origem (um ambiente
    -- cuja origem sumiu fica em Projetos, para não desaparecer).
    local origins: { Node } = {}
    local environments: { Protocol.Project } = {}
    for _, project in ipairs(projects) do
        local is_environment = project.environment ~= nil
        if project.infra_host then
            infra_host[project.id] = true
        elseif is_environment then
            table.insert(environments, project)
        else
            local child = folder(
                node(
                    projects_root,
                    "p:" .. safe(project.id),
                    "project",
                    project.id,
                    project.name
                ),
                "📁"
            )
            child.type_label = i18n.tr("projeto")
            child.modified_at = project.created_at
            by_project[project.id] = child
            table.insert(origins, child)
        end
    end
    table.sort(origins, by_name)

    -- Serviços na ordem do snapshot (a que o usuário arrumou no projeto).
    local services_of: {
        [string]: { Protocol.Service },
    } = {}
    for _, entry in ipairs(services) do
        local record = entry.service
        local project_id = record.spec.project_id
        services_of[project_id] = services_of[project_id] or {}
        table.insert(services_of[project_id], record)
    end

    local jobs_of: { [string]: { Protocol.JobSummary } } = {}
    for _, summary in ipairs(jobs) do
        local project_id = summary.job.project_id
        jobs_of[project_id] = jobs_of[project_id] or {}
        table.insert(jobs_of[project_id], summary)
    end

    local links_of: { [string]: { Protocol.InfraItem } } = {}
    for _, item in ipairs(infra) do
        for project_id in pairs(infra_projects(item)) do
            links_of[project_id] = links_of[project_id] or {}
            table.insert(links_of[project_id], item)
        end
    end

    -- O conteúdo de uma pasta de projeto ou ambiente: serviços, atalhos da
    -- Infra e jobs.
    local function fill_project(parent: Node, project_id: string): ()
        for _, record in ipairs(services_of[project_id] or {}) do
            local child = add(
                parent,
                node(
                    parent,
                    "s:" .. safe(record.id),
                    "service",
                    record.id,
                    record.spec.name
                )
            )
            child.in_environment = parent.kind == "environment"
            fill_service(child, record)
        end
        local links = links_of[project_id] or {}
        table.sort(links, function(left, right)
            return lower(left.name) < lower(right.name)
        end)
        for _, item in ipairs(links) do
            local child = add(
                parent,
                node(
                    parent,
                    "l:" .. safe(item.service_id),
                    "infra_link",
                    item.service_id,
                    item.name
                )
            )
            child.type_label = item.product
            child.status_kind = Util.status_kind(item.status)
            child.status_label = (Util.status_label_color(item.status))
            child.has_access = table.find(item.project_ids or {}, project_id)
                ~= nil
            for _, resource in ipairs(item.resources or {}) do
                if resource.project_id == project_id then
                    table.insert(child.resources, resource)
                end
            end
            child.detail = link_detail(child.resources)
            file(child, "↗")
        end
        local project_jobs = jobs_of[project_id] or {}
        table.sort(project_jobs, function(left, right)
            return lower(left.job.name) < lower(right.job.name)
        end)
        for _, summary in ipairs(project_jobs) do
            fill_job(
                add(
                    parent,
                    node(
                        parent,
                        "j:" .. safe(summary.job.id),
                        "job",
                        summary.job.id,
                        summary.job.name
                    )
                ),
                summary
            )
        end
    end

    for _, origin in ipairs(origins) do
        fill_project(origin, origin.ref)
    end

    table.sort(environments, function(left, right)
        return lower(left.name) < lower(right.name)
    end)
    for _, project in ipairs(environments) do
        local environment = project.environment :: Protocol.EnvironmentOf
        local origin = by_project[environment.origin_project_id]
        local name = if environment.name ~= ""
            then environment.name
            else project.name
        local child = folder(
            node(
                origin or projects_root,
                "e:" .. safe(project.id),
                "environment",
                project.id,
                name
            ),
            "📁"
        )
        child.type_label = i18n.tr("ambiente")
        child.modified_at = project.created_at
        fill_project(child, project.id)
        child.detail = string.format(
            i18n.tr("%d serviço(s)"),
            #(services_of[project.id] or {})
        )
        if origin then
            add(origin, child)
        else
            table.insert(origins, child)
        end
    end

    for _, origin in ipairs(origins) do
        add(projects_root, origin)
    end
    projects_root.detail = string.format(i18n.tr("%d item(ns)"), #origins)

    -- A Infra: o projeto `infra_host` sai da lista e vira a pasta especial,
    -- com uma subpasta por categoria.
    local infra_root =
        folder(node(nil, "infra", "infra_root", "infra", "Infra"), "🗄")
    infra_root.type_label = i18n.tr("pasta do sistema")
    for _, category in ipairs(INFRA_CATEGORIES) do
        local items: { Protocol.InfraItem } = {}
        for _, item in ipairs(infra) do
            if item.category == category.category then
                table.insert(items, item)
            end
        end
        table.sort(items, function(left, right)
            return lower(left.name) < lower(right.name)
        end)
        local category_node = folder(
            add(
                infra_root,
                node(
                    infra_root,
                    "c:" .. category.category,
                    "infra_category",
                    category.category,
                    i18n.t(category.label)
                )
            ),
            "📁"
        )
        category_node.type_label = i18n.tr("categoria")
        category_node.detail = string.format(i18n.tr("%d item(ns)"), #items)
        for _, item in ipairs(items) do
            local child = add(
                category_node,
                node(
                    category_node,
                    "i:" .. safe(item.service_id),
                    "infra_item",
                    item.service_id,
                    item.name
                )
            )
            child.type_label = item.product
            child.status_kind = Util.status_kind(item.status)
            child.status_label = (Util.status_label_color(item.status))
            local count = 0
            for _ in pairs(infra_projects(item)) do
                count += 1
            end
            child.detail =
                string.format(i18n.tr("%d projeto(s) com acesso"), count)
            file(
                child,
                if category.category == "Storage" then "🪣" else "🛢"
            )
        end
    end
    table.insert(roots, infra_root)
    table.insert(roots, network_root(input.network))

    local index: Index = {}
    local function walk(list: { Node }): ()
        for _, item in ipairs(list) do
            index[item.path] = item
            walk(item.children)
        end
    end
    walk(roots)
    return roots, index
end

--- A pasta que a lista da direita mostra para o nó escolhido: ele mesmo se é
--- pasta, senão a pasta onde ele está.
function M.folder_of(index: Index, path: string): Node?
    local chosen = index[path]
    if not chosen then
        return nil
    end
    if chosen.is_folder then
        return chosen
    end
    return index[chosen.parent]
end

-- O tom do estado, que pinta o ponto e o selo: um dos modificadores
-- `--ok/--bad/--warn/--info/--muted` do markup, ou `none` sem estado.
function M.tone(item: Node): string
    return if DOTS[item.status_kind] then item.status_kind else "none"
end

-- Os ícones monocromáticos (assets/icons/ex-*.svg), pelo glifo do rótulo da
-- árvore.
local SVG_OF_ICON: { [string]: string } = {
    ["📁"] = "folder",
    ["📄"] = "file",
    ["🛢"] = "database",
    ["🪣"] = "archive",
    ["⏱"] = "clock",
    ["↗"] = "link",
    ["🗄"] = "server",
    ["🌐"] = "globe",
    ["🖥"] = "server",
}

local function svg_name(item: Node, opened: boolean?): string
    local name = SVG_OF_ICON[item.icon] or "file"
    if name == "folder" and opened then
        name = "folder-open"
    end
    return "assets/icons/ex-" .. name .. ".svg"
end

-- A cor do ícone: azul no projeto, verde no que vem da Infra, cinza no resto.
local function hue(item: Node): string
    local kind = item.kind
    if kind == "project" or kind == "projects_root" then
        return "accent"
    elseif
        kind == "infra_root"
        or kind == "infra_item"
        or kind == "infra_link"
        or kind == "remote_infra"
        or kind == "remote_infra_item"
    then
        return "green"
    elseif kind == "network_root" or kind == "remote_server" then
        return "accent"
    end
    return "muted"
end

-- A legenda curta sob o nome, na vista de ícones: `serviço · rodando`.
local function caption(item: Node): string
    local extra = if item.status_label ~= ""
        then item.status_label
        else item.detail
    if item.type_label == "" then
        return extra
    end
    if extra == "" then
        return item.type_label
    end
    return item.type_label .. " · " .. extra
end

--- Um nó visível, como a árvore da esquerda o desenha.
export type TreeRow = {
    id: string,
    kind: Kind,
    name: string,
    has_content: boolean,
    in_environment: boolean,
    svg: string,
    hue: string,
    tone: string,
    depth: number,
    chevron: string,
    selected: boolean,
    strong: boolean,
    sep: boolean,
    has_access: boolean,
    has_resource: boolean,
}

--- Um item da pasta aberta, na grade ou na tabela.
export type FolderRow = {
    id: string,
    kind: Kind,
    name: string,
    short_name: string,
    tile_name: string,
    short_detail: string,
    detail_tip: string,
    has_content: boolean,
    in_environment: boolean,
    icon: string,
    hue: string,
    type: string,
    status: string,
    tone: string,
    detail: string,
    caption: string,
    modified_at: string,
    selected: boolean,
    -- Escolhido junto com outros: o botão direito mostra o menu do grupo.
    grouped: boolean,
    has_access: boolean,
    has_resource: boolean,
    -- O que a `surface` lê: a chave, a célula gravada e se arrastar rearranja
    -- (um item da Infra é levado a um projeto em vez disso).
    key: string,
    movable: boolean,
    column: number?,
    row: number?,
}

--- A árvore como a tela a desenha: só os nós visíveis (os pais abertos), na
--- ordem, cada um com a profundidade, a seta de abrir e se é o escolhido. A
--- Infra abre um grupo novo (`sep`), com a linha
--- divisória antes.
function M.flat(
    roots: { Node },
    opened: { [string]: boolean },
    selected: string
): { TreeRow }
    local out = {}
    local function walk(list: { Node }, depth: number): ()
        for position, item in ipairs(list) do
            local has_children = #item.children > 0
            local is_open = has_children and opened[item.path] == true
            local sep = depth == 0
                and position > 1
                and (item.kind == "infra_root" or item.kind == "network_root")
            table.insert(out, {
                id = item.path,
                kind = item.kind,
                name = item.name,
                has_content = M.has_content(item),
                in_environment = item.in_environment,
                svg = svg_name(item, is_open),
                hue = hue(item),
                tone = M.tone(item),
                depth = math.min(depth, 6),
                chevron = if not has_children
                    then ""
                    elseif is_open then "assets/icons/ex-chevron-down.svg"
                    else "assets/icons/ex-chevron-right.svg",
                selected = item.path == selected,
                strong = depth == 0 and item.is_folder,
                sep = sep,
                has_access = item.has_access,
                has_resource = #item.resources > 0,
            })
            if is_open then
                walk(item.children, depth + 1)
            end
        end
    end
    walk(roots, 0)
    return out
end

--- Se a pasta tem serviço ou job dentro: o daemon recusa excluir um projeto
--- assim.
function M.has_content(item: Node): boolean
    for _, child in ipairs(item.children) do
        if child.kind == "service" or child.kind == "job" then
            return true
        end
    end
    return false
end

--- As linhas de uma lista de nós (a pasta aberta, ou as raízes).
function M.rows_of(list: { Node }): { FolderRow }
    local out: { FolderRow } = {}
    for _, child in ipairs(list) do
        table.insert(out, {
            id = child.path,
            -- O tipo escolhe o menu de botão direito da linha.
            kind = child.kind,
            name = child.name,
            short_name = Util.ellipsis(child.name, NAME_LIMIT),
            tile_name = Util.ellipsis(child.name, TILE_LIMIT),
            short_detail = Util.ellipsis(child.detail, DETAIL_LIMIT),
            -- O balão com o texto inteiro, só quando ele foi cortado.
            detail_tip = if Util.ellipsis(child.detail, DETAIL_LIMIT)
                    ~= child.detail
                then child.detail
                else "",
            has_content = M.has_content(child),
            in_environment = child.in_environment,
            icon = svg_name(child),
            hue = hue(child),
            type = child.type_label,
            status = child.status_label,
            tone = M.tone(child),
            detail = child.detail,
            caption = caption(child),
            modified_at = child.modified_at,
            selected = false,
            grouped = false,
            has_access = child.has_access,
            has_resource = #child.resources > 0,
            key = child.path,
            movable = child.kind ~= "infra_item",
        })
    end
    return out
end

--- As linhas da lista da direita: os filhos da pasta, na ordem da árvore.
function M.rows(folder_node: Node?): { FolderRow }
    if not folder_node then
        return {}
    end
    return M.rows_of(folder_node.children)
end

--- O caminho legível no topo: `loja › homologação › api`.
function M.crumb(index: Index, path: string): string
    local names = {}
    local current = index[path]
    while current do
        table.insert(names, 1, current.name)
        current = index[current.parent]
    end
    return table.concat(names, " › ")
end

--- O endereço de um caminho: `rp://loja/worker`, `rp://Infra/Bancos`. A
--- pasta `Projetos` só aparece no endereço dela mesma.
function M.address(index: Index, path: string): string
    local names = {}
    local current = index[path]
    while current do
        if current.kind ~= "projects_root" or #names == 0 then
            table.insert(names, 1, current.name)
        end
        current = index[current.parent]
    end
    return M.ADDRESS_SCHEME .. table.concat(names, "/")
end

local function child_named(list: { Node }, name: string): Node?
    for _, item in ipairs(list) do
        if lower(item.name) == name then
            return item
        end
    end
    return nil
end

--- O caminho de um endereço digitado, sem distinguir maiúsculas e com o
--- `rp://` opcional. `""` é a raiz; `nil`, um endereço que não existe.
function M.resolve(roots: { Node }, address: string): string?
    local text = string.gsub(address, "^%s*[rR][pP]:/*", "")
    local found: Node? = nil
    local list = roots
    for _, part in ipairs(string.split(text, "/")) do
        local name = lower((string.gsub(part, "^%s*(.-)%s*$", "%1")))
        if name ~= "" then
            local item = child_named(list, name)
            if not item and not found then
                for _, root in ipairs(roots) do
                    if root.kind == "projects_root" then
                        item = child_named(root.children, name)
                    end
                end
            end
            if not item then
                return nil
            end
            found = item
            list = item.children
        end
    end
    return if found then found.path else ""
end

--- O nó de um objeto do daemon (`kind` + `ref`), onde quer que esteja. Um
--- serviço também é achado como item da Infra.
function M.find(index: Index, kind: string, ref: string): Node?
    local second: Node? = nil
    for _, item in pairs(index) do
        if item.ref == ref then
            if item.kind == kind then
                return item
            elseif
                (kind == "service" and item.kind == "infra_item")
                or (kind == "project" and item.kind == "environment")
            then
                second = item
            end
        end
    end
    return second
end

--- O ícone monocromático de um nó (as abas e a barra de endereço).
function M.icon(item: Node?): string
    return if item then svg_name(item) else "assets/icons/ex-server.svg"
end

--- Os caminhos de todos os ancestrais de um nó, para abrir a árvore até ele.
function M.ancestors(path: string): { string }
    local out = {}
    local parts = string.split(path, "/")
    local current = ""
    for position = 1, #parts - 1 do
        current = if current == ""
            then parts[position]
            else current .. "/" .. parts[position]
        table.insert(out, current)
    end
    return out
end

return M
