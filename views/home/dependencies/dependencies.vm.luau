--!strict
-- dependencies.vm.luau — o mapa de quem depende de quem entre os projetos. O
-- grafo vem do daemon (`DependencyGraph`); a posição dos cartões e das linhas,
-- de domain/dependency_layout.luau.

local Protocol = require("../../scripts/types/protocol")
local Stores = require("../../scripts/infra/screen_stores")
local State = require("../../scripts/infra/state")
local Layout = require("../../scripts/domain/dependency_layout")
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
type Relation = { from: string, to: string, reason: string }

-- O último grafo, para refazer o desenho a cada escolha sem ir ao daemon.
local graph: Graph? = nil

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

--- Refaz o desenho com o projeto escolhido em destaque.
function H.draw(vm: HomeDependenciesVm): ()
    local current = graph
    if not current then
        return
    end
    local layout = Layout.layout(current)
    local selected = vm.selected
    local is_related: { [string]: boolean } = {}
    local lines, arrows, strong_lines, strong_arrows, faint =
        {}, {}, {}, {}, {}
    for _, link in ipairs(layout.links) do
        local line = Layout.line_path(layout, link)
        local arrow = Layout.arrow_path(layout, link)
        if selected == "" then
            table.insert(lines, line)
            table.insert(arrows, arrow)
        elseif link.from == selected or link.to == selected then
            is_related[link.from] = true
            is_related[link.to] = true
            table.insert(strong_lines, line)
            table.insert(strong_arrows, arrow)
        else
            table.insert(faint, line)
        end
    end
    -- A classe do cartão, para o destaque.
    local function tone(id: string): string
        if selected == "" then
            return ""
        elseif id == selected then
            return "dependencies__card--selected"
        end
        return if is_related[id]
            then "dependencies__card--linked"
            else "dependencies__card--dimmed"
    end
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
            tone = tone(id),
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
    vm.lines = join(lines)
    vm.arrows = join(arrows)
    vm.strong_lines = join(strong_lines)
    vm.strong_arrows = join(strong_arrows)
    vm.faint_lines = join(faint)
    vm.map_width = layout.width
    vm.map_height = layout.height

    local project = project_of(current, selected)
    vm.selected_name = if project then project.name else ""
    publish_relations(vm, current, selected)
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
    H.draw(vm)
end

return {
    store = Stores.dependencies,
    state = {
        cards = json.array({}),
        isolated = json.array({}),
        lines = "",
        arrows = "",
        strong_lines = "",
        strong_arrows = "",
        faint_lines = "",
        map_width = 0,
        map_height = 0,
        selected = "",
        selected_name = "",
        needs = json.array({}),
        used_by = json.array({}),
        inside = json.array({}),
        load_problem = "",
        is_loading = false,
    },
    reset_on = { "rev" },
    init = function(vm: HomeDependenciesVm)
        vm.selected = Stores.dependencies.dependencies_selected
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
        clear_selection = function(vm: HomeDependenciesVm)
            vm.selected = ""
            Stores.dependencies.set { dependencies_selected = "" }
            H.draw(vm)
        end,
        open_project = function(vm: HomeDependenciesVm)
            local project = graph and project_of(graph, vm.selected)
            if not project then
                return
            end
            if project.infra_host then
                MiniApps.open {
                    view = "infra",
                    title = i18n.t("desktop.menu_infra"),
                }
            else
                MiniApps.open_explorer("project|" .. vm.selected .. "|")
            end
        end,
    },
}
