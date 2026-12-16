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
    | "system"

export type Node = {
    id: string,
    path: string,
    parent: string,
    kind: Kind,
    -- O id do objeto no daemon (projeto, serviço, job) ou, numa pasta do
    -- sistema, a visão do shell que ela abre.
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
}

export type Index = { [string]: Node }

export type Input = {
    projects: { SnapshotTypes.SnapshotProject }?,
    services: { SnapshotTypes.SnapshotService }?,
    jobs: { Protocol.JobSummary }?,
    infra: { Protocol.InfraItem }?,
}

-- As telas globais são acessadas por outros pontos da interface, não como
-- pastas especiais no Explorador.
M.SYSTEM_FOLDERS = {}

-- A pasta raiz que reúne os projetos.
M.PROJECTS_PATH = "projects"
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

local function service_icon(spec: any): string
    local product = lower(tostring(spec and spec.product or ""))
    return if DATABASE_PRODUCTS[product] then "🛢" else "📄"
end

local function service_type(spec: any): string
    local product = tostring(spec and spec.product or "")
    if product ~= "" then
        return product
    end
    return i18n.tr("serviço")
end

local function service_detail(spec: any): string
    local domains = spec and spec.domains
    if type(domains) == "table" and domains[1] and domains[1].domain then
        return tostring(domains[1].domain)
    end
    local domain = spec and spec.domain
    if type(domain) == "string" and domain ~= "" then
        return domain
    end
    return ""
end

local function fill_service(child: Node, record: any): Node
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
    local environments: { SnapshotTypes.SnapshotProject } = {}
    for _, project in ipairs(projects) do
        if project.infra_host then
            infra_host[project.id] = true
        elseif project.environment then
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
    local services_of: { [string]: { any } } = {}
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
            fill_service(
                add(
                    parent,
                    node(
                        parent,
                        "s:" .. safe(record.id),
                        "service",
                        record.id,
                        record.spec.name
                    )
                ),
                record
            )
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
            child.detail = i18n.tr("da Infra")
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

    for _, system in ipairs(M.SYSTEM_FOLDERS) do
        local child = node(
            nil,
            "sys:" .. system.view,
            "system",
            system.view,
            i18n.t(system.label)
        )
        child.icon = "⚙"
        child.label = "⚙ " .. child.name
        child.type_label = i18n.tr("pasta do sistema")
        table.insert(roots, child)
    end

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
    if chosen.is_folder or chosen.kind == "system" then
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
-- árvore; as pastas do sistema têm um por tela.
local SVG_OF_ICON: { [string]: string } = {
    ["📁"] = "folder",
    ["📄"] = "file",
    ["🛢"] = "database",
    ["🪣"] = "archive",
    ["⏱"] = "clock",
    ["↗"] = "link",
    ["🗄"] = "server",
}

local SVG_OF_VIEW: { [string]: string } = {
    deploy_engine = "layers",
    running = "activity",
    deployments = "box",
    monitoring = "activity",
    schedules = "clock",
    volumes = "hard-drive",
    runtime = "cpu",
    ingress = "globe",
    settings = "box",
}

local function svg_name(item: Node, opened: boolean?): string
    local name = if item.kind == "system"
        then SVG_OF_VIEW[item.ref] or "layers"
        else SVG_OF_ICON[item.icon] or "file"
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
    then
        return "green"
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

--- A árvore como a tela a desenha: só os nós visíveis (os pais abertos), na
--- ordem, cada um com a profundidade, a seta de abrir e se é o escolhido. A
--- Infra e as pastas do sistema abrem um grupo novo (`sep`), com a linha
--- divisória antes.
function M.flat(
    roots: { Node },
    opened: { [string]: boolean },
    selected: string
): { any }
    local out = {}
    local function walk(list: { Node }, depth: number): ()
        for position, item in ipairs(list) do
            local has_children = #item.children > 0
            local is_open = has_children and opened[item.path] == true
            local sep = depth == 0
                and position > 1
                and (
                    item.kind == "infra_root"
                    or (
                        item.kind == "system"
                        and list[position - 1].kind ~= "system"
                    )
                )
            table.insert(out, {
                id = item.path,
                kind = item.kind,
                name = item.name,
                has_content = M.has_content(item),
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
function M.rows_of(list: { Node }): { any }
    local out = {}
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
            icon = svg_name(child),
            hue = hue(child),
            type = child.type_label,
            status = child.status_label,
            tone = M.tone(child),
            detail = child.detail,
            caption = caption(child),
            modified_at = child.modified_at,
        })
    end
    return out
end

--- As linhas da lista da direita: os filhos da pasta, na ordem da árvore.
function M.rows(folder_node: Node?): { any }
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
