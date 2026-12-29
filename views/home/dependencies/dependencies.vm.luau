--!strict
-- dependencies.vm.luau — quem depende de quem, em três exibições: a plana (um
-- cartão por projeto, domain/dependency_layout.luau), a árvore e o grafo (os
-- serviços, domain/service_graph.luau). Os dados vêm do daemon
-- (`DependencyGraph`).

local Protocol = require("../../scripts/types/protocol")
local Stores = require("../../scripts/infra/screen_stores")
local State = require("../../scripts/infra/state")
local Layout = require("../../scripts/domain/dependency_layout")
local ServiceGraph = require("../../scripts/domain/service_graph")
local MiniApps = require("../../scripts/handlers/shell/mini_apps")

local H = {}

type Graph = Protocol.DependencyGraph
type Edge = Protocol.DependencyEdge

type Card = {
    id: string,
    name: string,
    detail: string,
    icon: string,
    x: number,
    y: number,
    -- "" | "selected" | "linked" | "dimmed"
    tone: string,
}
type Branch = {
    id: string,
    node: string,
    name: string,
    detail: string,
    icon: string,
    -- "" quando não há o que abrir.
    chevron: string,
    indent: number,
    -- "" | "ok" | "muted"
    dot: string,
    tone: string,
}
type ProjectOption = { id: string, name: string }
type Relation = { from: string, to: string, reason: string }

-- O último grafo, para refazer o desenho a cada escolha sem ir ao daemon.
local graph: Graph? = nil
-- Os ramos da árvore que a pessoa abriu ou fechou, pelo id da linha.
local toggled: { [string]: boolean } = {}

local function reason(kind: string): string
    if kind == "Link" then
        return i18n.tr("vínculo")
    elseif kind == "DependsOn" then
        return i18n.tr("dependência declarada")
    elseif kind == "Uses" then
        return i18n.tr("usa o servidor compartilhado")
    end
    return i18n.tr("tem acesso, sem usar")
end

local function project_of(
    current: Graph,
    id: string
): Protocol.DependencyProject?
    for _, project in ipairs(current.projects) do
        if project.id == id then
            return project
        end
    end
    return nil
end

local function service_name(
    project: Protocol.DependencyProject?,
    id: string?
): string
    if project and id then
        for _, service in ipairs(project.services) do
            if service.id == id then
                return service.name
            end
        end
    end
    return i18n.tr("o projeto")
end

local function services_label(project: Protocol.DependencyProject): string
    local running = 0
    for _, service in ipairs(project.services) do
        if service.is_running then
            running += 1
        end
    end
    return string.format(i18n.tr("%d de %d no ar"), running, #project.services)
end

local function icon(project: Protocol.DependencyProject): string
    return if project.infra_host
        then "assets/icons/ex-database.svg"
        else "assets/icons/ex-folder.svg"
end

--- As linhas do painel: de que o projeto escolhido depende, quem depende dele
--- e as ligações entre os serviços dele.
local function publish_relations(
    vm: HomeDependenciesVm,
    current: Graph,
    selected: string
): ()
    local needs: { Relation } = json.array({})
    local used_by: { Relation } = json.array({})
    local inside: { Relation } = json.array({})
    local function relation(edge: Edge, is_inside: boolean): Relation
        local from = project_of(current, edge.from_project)
        local to = project_of(current, edge.to_project)
        local source = service_name(from, edge.from_service)
        local target = service_name(to, edge.to_service)
        if not is_inside then
            if edge.from_project == selected then
                target = (if to then to.name else "?") .. " › " .. target
            else
                source = (if from then from.name else "?") .. " › " .. source
            end
        end
        return { from = source, to = target, reason = reason(edge.kind) }
    end
    for _, edge in ipairs(current.edges) do
        if edge.from_project == selected and edge.to_project == selected then
            table.insert(inside, relation(edge, true))
        elseif edge.from_project == selected then
            table.insert(needs, relation(edge, false))
        elseif edge.to_project == selected then
            table.insert(used_by, relation(edge, false))
        end
    end
    vm.needs = needs
    vm.used_by = used_by
    vm.inside = inside
end

local function join(paths: { string }): string
    return table.concat(paths, " ")
end

-- As linhas e setas, separadas pelo destaque: sem escolha, todas iguais; com
-- escolha, fortes as que tocam o escolhido e apagadas as outras.
type Stroke = { from: string, to: string, line: string, arrow: string }
local function publish_strokes(
    vm: HomeDependenciesVm,
    strokes: { Stroke },
    selected: string
): { [string]: boolean }
    local is_related: { [string]: boolean } = {}
    local lines, arrows, strong_lines, strong_arrows, faint =
        {}, {}, {}, {}, {}
    for _, stroke in ipairs(strokes) do
        if selected == "" then
            table.insert(lines, stroke.line)
            table.insert(arrows, stroke.arrow)
        elseif stroke.from == selected or stroke.to == selected then
            is_related[stroke.from] = true
            is_related[stroke.to] = true
            table.insert(strong_lines, stroke.line)
            table.insert(strong_arrows, stroke.arrow)
        else
            table.insert(faint, stroke.line)
        end
    end
    vm.lines = join(lines)
    vm.arrows = join(arrows)
    vm.strong_lines = join(strong_lines)
    vm.strong_arrows = join(strong_arrows)
    vm.faint_lines = join(faint)
    return is_related
end

-- A classe do cartão, para o destaque.
local function card_tone(
    id: string,
    selected: string,
    is_related: { [string]: boolean }
): string
    if selected == "" then
        return ""
    elseif id == selected then
        return "dependencies__card--selected"
    end
    return if is_related[id]
        then "dependencies__card--linked"
        else "dependencies__card--dimmed"
end

-- A plana: um cartão por projeto.
local function draw_flat(vm: HomeDependenciesVm, current: Graph): ()
    local layout = Layout.layout(current)
    local selected = vm.selected
    local strokes: { Stroke } = {}
    for _, link in ipairs(layout.links) do
        table.insert(strokes, {
            from = link.from,
            to = link.to,
            line = Layout.line_path(layout, link),
            arrow = Layout.arrow_path(layout, link),
        })
    end
    local is_related = publish_strokes(vm, strokes, selected)
    local cards: { Card } = json.array({})
    local loose: { Card } = json.array({})
    local function add(list: { Card }, id: string, x: number, y: number): ()
        local project = project_of(current, id)
        if not project then
            return
        end
        table.insert(list, {
            id = id,
            name = project.name,
            detail = services_label(project),
            icon = icon(project),
            x = x,
            y = y,
            tone = card_tone(id, selected, is_related),
        })
    end
    for _, column in ipairs(layout.columns) do
        for _, id in ipairs(column) do
            local position = layout.positions[id]
            add(cards, id, position.x, position.y)
        end
    end
    for _, id in ipairs(layout.isolated) do
        add(loose, id, 0, 0)
    end
    vm.cards = cards
    vm.isolated = loose
    vm.map_width = layout.width
    vm.map_height = layout.height

    local project = project_of(current, selected)
    vm.selected_name = if project then project.name else ""
    vm.selected_detail = ""
    publish_relations(vm, current, selected)
end

local function node_icon(node: ServiceGraph.Node): string
    if node.is_project then
        return "assets/icons/ex-folder.svg"
    end
    return if node.is_infra
        then "assets/icons/ex-database.svg"
        else "assets/icons/ex-box.svg"
end

local function reasons(kinds: { string }): string
    local names: { string } = {}
    for _, kind in ipairs(kinds) do
        table.insert(names, reason(kind))
    end
    return table.concat(names, " + ")
end

local function node_detail(node: ServiceGraph.Node): string
    if node.is_project then
        return i18n.tr("projeto")
    end
    return node.project_name
        .. " · "
        .. (if node.is_running then i18n.tr("no ar") else i18n.tr("parado"))
end

-- A árvore: as pastas dos projetos e, em cada uma, do serviço que ninguém usa
-- até o mais usado.
local function draw_tree(vm: HomeDependenciesVm, model: ServiceGraph.Model): ()
    local rows: { Branch } = json.array({})
    for _, row in ipairs(ServiceGraph.tree(model, vm.selected, toggled)) do
        local notes: { string } = {}
        if row.project_name ~= "" then
            table.insert(notes, row.project_name)
        end
        if #row.kinds > 0 then
            table.insert(notes, reasons(row.kinds))
        end
        if row.via ~= "" then
            table.insert(
                notes,
                string.format(i18n.tr("também via %s"), row.via)
            )
        end
        if row.is_cycle then
            table.insert(notes, i18n.tr("ciclo: já está acima"))
        end
        local icon_path = "assets/icons/ex-box.svg"
        if row.is_folder then
            icon_path = if row.is_infra
                then "assets/icons/ex-database.svg"
                else "assets/icons/ex-folder.svg"
        elseif model.nodes[row.node].is_infra then
            icon_path = "assets/icons/ex-database.svg"
        end
        local chevron = ""
        if row.has_children then
            chevron = if row.is_open
                then "assets/icons/ex-chevron-down.svg"
                else "assets/icons/ex-chevron-right.svg"
        end
        local is_selected = row.node ~= "" and row.node == vm.service
        table.insert(rows, {
            id = row.id,
            node = row.node,
            name = row.name,
            detail = table.concat(notes, " · "),
            icon = icon_path,
            chevron = chevron,
            indent = 8 + row.depth * 22,
            dot = if row.is_folder
                then ""
                elseif row.is_running then "ok"
                else "muted",
            tone = if is_selected
                then "dependencies__branch--selected"
                else "",
        })
    end
    vm.branches = rows
end

-- O grafo: cada serviço uma vez só, quem usa acima do usado.
local function draw_graph(
    vm: HomeDependenciesVm,
    model: ServiceGraph.Model
): ()
    local shown = if vm.selected == ""
        then model
        else ServiceGraph.only_project(model, vm.selected)
    local layout = ServiceGraph.layout(shown)
    local strokes: { Stroke } = {}
    for _, link in ipairs(layout.links) do
        table.insert(strokes, {
            from = link.from,
            to = link.to,
            line = ServiceGraph.line_path(link),
            arrow = ServiceGraph.arrow_path(link),
        })
    end
    -- O escolhido pode ter ficado fora do filtro: aí nada se apaga.
    local selected = if layout.positions[vm.service] then vm.service else ""
    local is_related = publish_strokes(vm, strokes, selected)
    local cards: { Card } = json.array({})
    for _, id in ipairs(shown.order) do
        local node = model.nodes[id]
        table.insert(cards, {
            id = id,
            name = node.name,
            detail = node_detail(node),
            icon = node_icon(node),
            x = layout.positions[id].x,
            y = layout.positions[id].y,
            tone = card_tone(id, selected, is_related),
        })
    end
    vm.cards = cards
    vm.map_width = layout.width
    vm.map_height = layout.height
end

-- O painel do serviço escolhido: o que ele usa e quem o usa.
local function publish_service(
    vm: HomeDependenciesVm,
    model: ServiceGraph.Model
): ()
    local node: ServiceGraph.Node? = model.nodes[vm.service]
    local needs: { Relation } = json.array({})
    local used_by: { Relation } = json.array({})
    if node then
        local function label(id: string): string
            local other = model.nodes[id]
            return if other.is_project
                    or other.project_id == node.project_id
                then other.name
                else other.project_name .. " › " .. other.name
        end
        for _, link in ipairs(model.links) do
            local list = if link.from == node.id
                then needs
                elseif link.to == node.id then used_by
                else nil
            if list then
                table.insert(list, {
                    from = label(link.from),
                    to = label(link.to),
                    reason = reasons(link.kinds),
                })
            end
        end
    end
    vm.selected_name = if node then node.name else ""
    vm.selected_detail = if node then node_detail(node) else ""
    vm.needs = needs
    vm.used_by = used_by
    vm.inside = json.array({})
end

--- Refaz a exibição aberta, com o escolhido em destaque.
function H.draw(vm: HomeDependenciesVm): ()
    local current = graph
    if not current then
        return
    end
    if vm.display == "flat" then
        draw_flat(vm, current)
        return
    end
    local model = ServiceGraph.build(current)
    if not model.nodes[vm.service] then
        vm.service = ""
    end
    vm.isolated = json.array({})
    vm.unlinked = if model.unlinked == 0
        then ""
        else string.format(
            i18n.tr("Serviços sem nenhuma ligação, fora do desenho: %d."),
            model.unlinked
        )
    if vm.display == "tree" then
        draw_tree(vm, model)
    else
        draw_graph(vm, model)
    end
    publish_service(vm, model)
end

function H.load(vm: HomeDependenciesVm): ()
    local api = State.api
    if not api then
        return
    end
    vm.is_loading = true
    local ok, response = api:rpc_checked("DependencyGraph")
    vm.is_loading = false
    if not ok or not response.DependencyGraph then
        local problem = if ok
            then i18n.tr("resposta inesperada do daemon")
            else tostring(response)
        -- Um daemon anterior não conhece o comando.
        vm.load_problem = if string.find(problem, "unknown variant", 1, true)
            then i18n.tr(
                "Este daemon ainda não informa as dependências: atualize-o "
                    .. "para ver o mapa."
            )
            else problem
        return
    end
    vm.load_problem = ""
    graph = response.DependencyGraph
    if graph and not project_of(graph, vm.selected) then
        vm.selected = ""
    end
    local options: { ProjectOption } =
        json.array({ { id = "", name = i18n.tr("Todos os projetos") } })
    for _, project in ipairs(if graph then graph.projects else {}) do
        table.insert(options, { id = project.id, name = project.name })
    end
    vm.filter_options = options
    H.draw(vm)
end

return {
    store = Stores.dependencies,
    state = {
        -- "flat" | "tree" | "graph"
        display = "flat",
        cards = json.array({}) :: { Card },
        branches = json.array({}) :: { Branch },
        filter_options = json.array({}) :: { ProjectOption },
        unlinked = "",
        isolated = json.array({}) :: { Card },
        lines = "",
        arrows = "",
        strong_lines = "",
        strong_arrows = "",
        faint_lines = "",
        map_width = 0,
        map_height = 0,
        -- O projeto escolhido na plana; nas outras duas, o filtro.
        selected = "",
        -- O serviço escolhido na árvore ou no grafo.
        service = "",
        selected_name = "",
        selected_detail = "",
        needs = json.array({}) :: { Relation },
        used_by = json.array({}) :: { Relation },
        inside = json.array({}) :: { Relation },
        load_problem = "",
        is_loading = false,
    },
    reset_on = { "rev" },
    init = function(vm: HomeDependenciesVm)
        vm.selected = Stores.dependencies.dependencies_selected
        vm.display = Stores.dependencies.dependencies_display
        vm.service = Stores.dependencies.dependencies_service
        H.load(vm)
    end,
    commands = {
        refresh = function(vm: HomeDependenciesVm)
            H.load(vm)
        end,
        -- Clicar de novo no escolhido solta a escolha.
        pick_project = function(vm: HomeDependenciesVm, id: string)
            vm.selected = if vm.selected == id then "" else id
            Stores.dependencies.set { dependencies_selected = vm.selected }
            H.draw(vm)
        end,
        --- Troca a exibição: "flat", "tree" ou "graph".
        show = function(vm: HomeDependenciesVm, display: string)
            vm.display = display
            Stores.dependencies.set { dependencies_display = display }
            H.draw(vm)
        end,
        filter_project = function(vm: HomeDependenciesVm, id: string)
            vm.selected = id
            Stores.dependencies.set { dependencies_selected = id }
            H.draw(vm)
        end,
        -- Um cartão do desenho: projeto na plana, serviço no grafo.
        pick_card = function(vm: HomeDependenciesVm, id: string)
            if vm.display == "flat" then
                vm.selected = if vm.selected == id then "" else id
                Stores.dependencies.set { dependencies_selected = vm.selected }
            else
                vm.service = if vm.service == id then "" else id
                Stores.dependencies.set { dependencies_service = vm.service }
            end
            H.draw(vm)
        end,
        -- Uma linha da árvore: a pasta abre e fecha, o serviço é escolhido.
        pick_branch = function(vm: HomeDependenciesVm, id: string)
            for _, row in ipairs(vm.branches) do
                if row.id == id and row.node ~= "" then
                    vm.service = if vm.service == row.node
                        then ""
                        else row.node
                    Stores.dependencies.set {
                        dependencies_service = vm.service,
                    }
                elseif row.id == id then
                    toggled[id] = row.chevron
                        == "assets/icons/ex-chevron-right.svg"
                end
            end
            H.draw(vm)
        end,
        toggle_branch = function(vm: HomeDependenciesVm, id: string)
            for _, row in ipairs(vm.branches) do
                if row.id == id then
                    toggled[id] = row.chevron
                        == "assets/icons/ex-chevron-right.svg"
                end
            end
            H.draw(vm)
        end,
        clear_selection = function(vm: HomeDependenciesVm)
            if vm.display == "flat" then
                vm.selected = ""
                Stores.dependencies.set { dependencies_selected = "" }
            else
                vm.service = ""
                Stores.dependencies.set { dependencies_service = "" }
            end
            H.draw(vm)
        end,
        open_selected = function(vm: HomeDependenciesVm)
            local id = vm.selected
            if vm.display ~= "flat" then
                local owner = string.match(vm.service, "^project:(.+)$")
                if not owner then
                    MiniApps.open_explorer("service|" .. vm.service .. "|")
                    return
                end
                id = owner
            end
            local project = graph and project_of(graph, id)
            if not project then
                return
            end
            if project.infra_host then
                MiniApps.open {
                    view = "infra",
                    title = i18n.t("desktop.menu_infra"),
                }
            else
                MiniApps.open_explorer("project|" .. id .. "|")
            end
        end,
    },
}
