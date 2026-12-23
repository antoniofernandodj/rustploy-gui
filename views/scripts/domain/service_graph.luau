--!strict
-- domain/service_graph.luau — as dependências serviço por serviço: a árvore e
-- o grafo da tela Dependências. Conta pura: recebe o `DependencyGraph` do
-- daemon. A webui faz a mesma conta (webui/service_graph.js); mudou aqui, muda
-- lá.

local Protocol = require("../types/protocol")

local M = {}

M.NODE_WIDTH = 210
M.NODE_HEIGHT = 62
M.PADDING = 20
local NODE_GAP = 28
local LAYER_GAP = 64
-- O corredor de uma ligação que pula uma camada.
local LANE_WIDTH = 16
local GROUP_GAP = 56
-- Cabe na janela padrão; mais largo que isso, o próximo grupo desce.
local MAX_ROW_WIDTH = 680

export type Point = { x: number, y: number }
export type Curve = { Point }

export type Node = {
    id: string,
    name: string,
    project_id: string,
    project_name: string,
    is_infra: boolean,
    -- O projeto que só tem acesso a um servidor (`project:<id>`).
    is_project: boolean,
    is_running: boolean,
}

-- `from` usa `to`. `is_used` é falso quando só há acesso.
export type Link = {
    from: string,
    to: string,
    kinds: { string },
    is_used: boolean,
}

export type Model = {
    nodes: { [string]: Node },
    -- Ids por projeto e nome.
    order: { string },
    links: { Link },
    -- Quantos serviços não têm ligação nenhuma.
    unlinked: number,
}

export type Row = {
    id: string,
    -- "" numa pasta de projeto.
    node: string,
    depth: number,
    name: string,
    is_folder: boolean,
    is_infra: boolean,
    -- Só quando não é o projeto da pasta.
    project_name: string,
    is_running: boolean,
    kinds: { string },
    is_used: boolean,
    has_children: boolean,
    is_open: boolean,
    is_cycle: boolean,
    -- O irmão que já leva a este serviço.
    via: string,
}

export type DrawnLink = {
    from: string,
    to: string,
    is_used: boolean,
    curves: { Curve },
}

export type Layout = {
    positions: { [string]: Point },
    links: { DrawnLink },
    width: number,
    height: number,
}

type Ids = { [string]: { string } }
type Numbers = { [string]: number }
type Set = { [string]: boolean }

--- Os serviços com alguma ligação e as ligações entre eles, uma por par e
--- sentido.
function M.build(graph: Protocol.DependencyGraph): Model
    local known: { [string]: Node } = {}
    local total = 0
    for _, project in ipairs(graph.projects) do
        local own = "project:" .. project.id
        known[own] = {
            id = own,
            name = project.name,
            project_id = project.id,
            project_name = project.name,
            is_infra = project.infra_host,
            is_project = true,
            is_running = false,
        }
        for _, service in ipairs(project.services) do
            total += 1
            known[service.id] = {
                id = service.id,
                name = service.name,
                project_id = project.id,
                project_name = project.name,
                is_infra = project.infra_host,
                is_project = false,
                is_running = service.is_running,
            }
        end
    end

    local nodes: { [string]: Node } = {}
    local order: { string } = {}
    local links: { Link } = {}
    local by_pair: { [string]: Link } = {}
    local function keep(node: Node): ()
        if not nodes[node.id] then
            nodes[node.id] = node
            table.insert(order, node.id)
        end
    end
    for _, edge in ipairs(graph.edges) do
        local from =
            known[edge.from_service or "project:" .. edge.from_project]
        local to = known[edge.to_service]
        if from and to and from.id ~= to.id then
            keep(from)
            keep(to)
            local pair = from.id .. ">" .. to.id
            if not by_pair[pair] then
                local link: Link =
                    { from = from.id, to = to.id, kinds = {}, is_used = false }
                by_pair[pair] = link
                table.insert(links, link)
            end
            local link = by_pair[pair]
            if not table.find(link.kinds, edge.kind) then
                table.insert(link.kinds, edge.kind)
            end
            link.is_used = link.is_used or edge.kind ~= "Access"
        end
    end
    table.sort(order, function(left, right)
        local a, b = nodes[left], nodes[right]
        local pa, pb =
            string.lower(a.project_name), string.lower(b.project_name)
        if pa ~= pb then
            return pa < pb
        end
        local na, nb = string.lower(a.name), string.lower(b.name)
        return if na == nb then left < right else na < nb
    end)
    local linked = 0
    for _, id in ipairs(order) do
        if not nodes[id].is_project then
            linked += 1
        end
    end
    return {
        nodes = nodes,
        order = order,
        links = links,
        unlinked = total - linked,
    }
end

--- Só o que toca o projeto: os serviços dele e os vizinhos diretos.
function M.only_project(model: Model, project_id: string): Model
    local links: { Link } = {}
    local kept: Set = {}
    for _, link in ipairs(model.links) do
        if
            model.nodes[link.from].project_id == project_id
            or model.nodes[link.to].project_id == project_id
        then
            table.insert(links, link)
            kept[link.from] = true
            kept[link.to] = true
        end
    end
    local order: { string } = {}
    for _, id in ipairs(model.order) do
        if kept[id] then
            table.insert(order, id)
        end
    end
    return {
        nodes = model.nodes,
        order = order,
        links = links,
        unlinked = model.unlinked,
    }
end

local function targets_of(model: Model): Ids
    local place: Numbers = {}
    local targets: Ids = {}
    for index, id in ipairs(model.order) do
        place[id] = index
        targets[id] = {}
    end
    for _, link in ipairs(model.links) do
        table.insert(targets[link.from], link.to)
    end
    for _, list in pairs(targets) do
        table.sort(list, function(a, b)
            return place[a] < place[b]
        end)
    end
    return targets
end

-- Quantas ligações há até o fim da cadeia mais comprida. Num ciclo, a que o
-- fecharia não conta.
local function levels_of(order: { string }, targets: Ids): Numbers
    local level: Numbers = {}
    local visiting: Set = {}
    local function visit(id: string): number
        if level[id] then
            return level[id]
        end
        visiting[id] = true
        local deepest = 0
        for _, target in ipairs(targets[id]) do
            if not visiting[target] then
                deepest = math.max(deepest, visit(target) + 1)
            end
        end
        visiting[id] = nil
        level[id] = deepest
        return deepest
    end
    for _, id in ipairs(order) do
        visit(id)
    end
    return level
end

local function reach_of(targets: Ids, start: string): Set
    local seen: Set = {}
    local pending = { start }
    while #pending > 0 do
        local id = table.remove(pending) :: string
        for _, target in ipairs(targets[id]) do
            if not seen[target] then
                seen[target] = true
                table.insert(pending, target)
            end
        end
    end
    return seen
end

--- As linhas visíveis da árvore, na ordem. `project_id` "" = todos. `toggled`
--- guarda o que a pessoa abriu ou fechou, pelo id da linha; sem isso, tudo
--- nasce aberto, menos um ramo repetido.
function M.tree(model: Model, project_id: string, toggled: Set): { Row }
    local targets = targets_of(model)
    local level = levels_of(model.order, targets)
    local reach: { [string]: Set } = {}
    local place: Numbers = {}
    for index, id in ipairs(model.order) do
        reach[id] = reach_of(targets, id)
        place[id] = index
    end
    local links: { [string]: Link } = {}
    for _, link in ipairs(model.links) do
        links[link.from .. ">" .. link.to] = link
    end

    local folders: { string } = {}
    local members: Ids = {}
    for _, id in ipairs(model.order) do
        local owner = model.nodes[id].project_id
        if project_id == "" or owner == project_id then
            if not members[owner] then
                members[owner] = {}
                table.insert(folders, owner)
            end
            table.insert(members[owner], id)
        end
    end

    local rows: { Row } = {}
    local function is_open(id: string, by_default: boolean): boolean
        if toggled[id] == nil then
            return by_default
        end
        return toggled[id]
    end

    for _, owner in ipairs(folders) do
        local expanded: Set = {}
        local emit_children: (string, string, number, Set) -> ()

        -- O irmão que já leva ao mesmo serviço: a ligação direta fica, com o
        -- aviso.
        local function sibling_to(parent: string, id: string): string
            for _, sibling in ipairs(targets[parent]) do
                if
                    sibling ~= id
                    and reach[sibling][id]
                    and not reach[id][sibling]
                then
                    return model.nodes[sibling].name
                end
            end
            return ""
        end

        local function emit(
            id: string,
            parent: string,
            path: string,
            depth: number,
            ancestors: Set
        ): ()
            local node = model.nodes[id]
            local is_cycle = ancestors[id] == true
            local has_children = not is_cycle and #targets[id] > 0
            local row_id = path .. "/" .. id
            local open = has_children and is_open(row_id, not expanded[id])
            local link: Link? = links[parent .. ">" .. id]
            table.insert(rows, {
                id = row_id,
                node = id,
                depth = depth,
                name = node.name,
                is_folder = false,
                is_infra = false,
                project_name = if node.project_id == owner
                    then ""
                    else node.project_name,
                is_running = node.is_running,
                kinds = if link then link.kinds else {},
                is_used = if link then link.is_used else true,
                has_children = has_children,
                is_open = open,
                is_cycle = is_cycle,
                via = if parent ~= "" and not is_cycle
                    then sibling_to(parent, id)
                    else "",
            })
            if has_children then
                expanded[id] = true
            end
            if open then
                ancestors[id] = true
                emit_children(id, row_id, depth + 1, ancestors)
                ancestors[id] = nil
            end
        end

        -- A cadeia mais comprida primeiro: assim se lê web → api → db.
        emit_children = function(id, path, depth, ancestors): ()
            local children: { string } = {}
            for _, child in ipairs(targets[id]) do
                table.insert(children, child)
            end
            table.sort(children, function(a, b)
                if level[a] ~= level[b] then
                    return level[a] > level[b]
                end
                return place[a] < place[b]
            end)
            for _, child in ipairs(children) do
                emit(child, id, path, depth, ancestors)
            end
        end

        local used: Set = {}
        for _, link in ipairs(model.links) do
            if
                model.nodes[link.from].project_id == owner
                and model.nodes[link.to].project_id == owner
            then
                used[link.to] = true
            end
        end
        local roots: { string } = {}
        local covered: Set = {}
        local function add_root(id: string): ()
            table.insert(roots, id)
            covered[id] = true
            for other in pairs(reach[id]) do
                covered[other] = true
            end
        end
        for _, id in ipairs(members[owner]) do
            if not used[id] then
                add_root(id)
            end
        end
        -- Num ciclo todos são usados: o primeiro não alcançado vira raiz.
        for _, id in ipairs(members[owner]) do
            if not covered[id] then
                add_root(id)
            end
        end

        local folder = "folder:" .. owner
        local sample = model.nodes[members[owner][1]]
        local open = is_open(folder, true)
        table.insert(rows, {
            id = folder,
            node = "",
            depth = 0,
            name = sample.project_name,
            is_folder = true,
            is_infra = sample.is_infra,
            project_name = "",
            is_running = false,
            kinds = {},
            is_used = true,
            has_children = true,
            is_open = open,
            is_cycle = false,
            via = "",
        })
        if open then
            for _, id in ipairs(roots) do
                -- O projeto que só tem acesso não é uma linha: os servidores
                -- ficam direto na pasta.
                if model.nodes[id].is_project then
                    emit_children(id, folder .. "/" .. id, 1, { [id] = true })
                else
                    emit(id, "", folder, 1, {})
                end
            end
        end
    end
    return rows
end

-- Os grupos de serviços ligados entre si, do maior para o menor.
local function groups_of(model: Model): { { string } }
    local near: Ids = {}
    for _, id in ipairs(model.order) do
        near[id] = {}
    end
    for _, link in ipairs(model.links) do
        table.insert(near[link.from], link.to)
        table.insert(near[link.to], link.from)
    end
    local group_of: Numbers = {}
    local groups: { { string } } = {}
    for _, start in ipairs(model.order) do
        if not group_of[start] then
            table.insert(groups, {})
            group_of[start] = #groups
            local pending = { start }
            while #pending > 0 do
                local id = table.remove(pending) :: string
                for _, other in ipairs(near[id]) do
                    if not group_of[other] then
                        group_of[other] = #groups
                        table.insert(pending, other)
                    end
                end
            end
        end
    end
    for _, id in ipairs(model.order) do
        table.insert(groups[group_of[id]], id)
    end
    table.sort(groups, function(a, b)
        return if #a == #b then group_of[a[1]] < group_of[b[1]] else #a > #b
    end)
    return groups
end

type Segment = { rank: number, top: string, bottom: string }
type Chain = {
    link: Link,
    -- De cima para baixo, com os corredores no meio.
    ids: { string },
    is_back: boolean,
    rank: number,
}
type Group = {
    ids: { string },
    chains: { Chain },
    center: Numbers,
    rank_of: Numbers,
    left: number,
    width: number,
    height: number,
}

local function crossings(segments: { Segment }, column: Numbers): number
    local count = 0
    for i, one in ipairs(segments) do
        for j = i + 1, #segments do
            local other = segments[j]
            if one.rank == other.rank then
                local top = column[one.top] - column[other.top]
                local bottom = column[one.bottom] - column[other.bottom]
                if top * bottom < 0 then
                    count += 1
                end
            end
        end
    end
    return count
end

local function copy_layers(layers: { { string } }): { { string } }
    local out: { { string } } = {}
    for _, layer in ipairs(layers) do
        table.insert(out, table.clone(layer))
    end
    return out
end

local function mean(list: { string }, values: Numbers): number
    local sum = 0
    for _, id in ipairs(list) do
        sum += values[id]
    end
    return sum / #list
end

-- Um grupo: camadas de cima para baixo, com um corredor em cada camada que uma
-- ligação pula.
local function layout_group(
    ids: { string },
    links: { Link },
    level: Numbers
): Group
    local highest = 0
    for _, id in ipairs(ids) do
        highest = math.max(highest, level[id])
    end
    local layers: { { string } } = {}
    for _ = 0, highest do
        table.insert(layers, {})
    end
    -- A camada de cada um, a partir de 1.
    local rank_of: Numbers = {}
    local width_of: Numbers = {}
    for _, id in ipairs(ids) do
        rank_of[id] = highest - level[id] + 1
        width_of[id] = M.NODE_WIDTH
        table.insert(layers[rank_of[id]], id)
    end
    local chains: { Chain } = {}
    local segments: { Segment } = {}
    for index, link in ipairs(links) do
        local is_back = rank_of[link.from] > rank_of[link.to]
        local top = if is_back then link.to else link.from
        local bottom = if is_back then link.from else link.to
        local chain: { string } = { top }
        for rank = rank_of[top] + 1, rank_of[bottom] - 1 do
            local lane = "lane:" .. index .. ":" .. rank
            width_of[lane] = LANE_WIDTH
            table.insert(layers[rank], lane)
            table.insert(chain, lane)
        end
        table.insert(chain, bottom)
        for step = 1, #chain - 1 do
            table.insert(segments, {
                rank = rank_of[top] + step - 1,
                top = chain[step],
                bottom = chain[step + 1],
            })
        end
        table.insert(chains, {
            link = link,
            ids = chain,
            is_back = is_back,
            rank = rank_of[top],
        })
    end

    -- Cada um perto dos seus vizinhos, indo e voltando; fica a ordem com menos
    -- cruzamentos.
    local above: Ids, below: Ids = {}, {}
    for _, layer in ipairs(layers) do
        for _, id in ipairs(layer) do
            above[id], below[id] = {}, {}
        end
    end
    for _, segment in ipairs(segments) do
        table.insert(above[segment.bottom], segment.top)
        table.insert(below[segment.top], segment.bottom)
    end
    local column: Numbers = {}
    for _, layer in ipairs(layers) do
        for index, id in ipairs(layer) do
            column[id] = index
        end
    end
    local best = copy_layers(layers)
    local fewest = crossings(segments, column)
    for sweep = 0, 7 do
        if fewest == 0 then
            break
        end
        local is_down = sweep % 2 == 0
        for step = 2, #layers do
            local layer = layers[if is_down then step else #layers + 1 - step]
            local near = if is_down then above else below
            local weight: Numbers = {}
            for index, id in ipairs(layer) do
                local own = if #near[id] > 0
                    then mean(near[id], column)
                    else index
                weight[id] = own + index / 10000
            end
            table.sort(layer, function(a, b)
                return weight[a] < weight[b]
            end)
            for index, id in ipairs(layer) do
                column[id] = index
            end
        end
        local count = crossings(segments, column)
        if count < fewest then
            fewest = count
            best = copy_layers(layers)
        end
    end

    -- O centro de cada um: a média dos vizinhos, sem ninguém invadir o lado.
    local center: Numbers = {}
    for _, layer in ipairs(best) do
        local x = 0
        for _, id in ipairs(layer) do
            center[id] = x + width_of[id] / 2
            x += width_of[id] + NODE_GAP
        end
    end
    for sweep = 0, 9 do
        for step = 1, #best do
            local layer =
                best[if sweep % 2 == 0 then step else #best + 1 - step]
            local from_left: { number } = {}
            for index, id in ipairs(layer) do
                local count = #above[id] + #below[id]
                local sum = 0
                for _, near in ipairs { above[id], below[id] } do
                    for _, other in ipairs(near) do
                        sum += center[other]
                    end
                end
                from_left[index] = if count > 0
                    then sum / count
                    else center[id]
            end
            local from_right = table.clone(from_left)
            local function apart(index: number): number
                return (width_of[layer[index]] + width_of[layer[index + 1]])
                        / 2
                    + NODE_GAP
            end
            for index = 2, #layer do
                from_left[index] = math.max(
                    from_left[index],
                    from_left[index - 1] + apart(index - 1)
                )
            end
            for index = #layer - 1, 1, -1 do
                from_right[index] = math.min(
                    from_right[index],
                    from_right[index + 1] - apart(index)
                )
            end
            for index, id in ipairs(layer) do
                center[id] = (from_left[index] + from_right[index]) / 2
            end
        end
    end
    local left, right = math.huge, -math.huge
    for _, layer in ipairs(best) do
        for _, id in ipairs(layer) do
            left = math.min(left, center[id] - width_of[id] / 2)
            right = math.max(right, center[id] + width_of[id] / 2)
        end
    end
    return {
        ids = ids,
        chains = chains,
        center = center,
        rank_of = rank_of,
        left = left,
        width = right - left,
        height = #layers * M.NODE_HEIGHT + (#layers - 1) * LAYER_GAP,
    }
end

-- As curvas de uma ligação, da borda de quem usa à borda do usado.
local function curves_of(
    group: Group,
    chain: Chain,
    x: number,
    y: number
): { Curve }
    local points: { Point } = {}
    for index, id in ipairs(chain.ids) do
        local rank = chain.rank + index - 2
        local top = y + rank * (M.NODE_HEIGHT + LAYER_GAP)
        -- A volta de um ciclo sai ao lado, para não cair em cima da ida.
        local at = x
            + group.center[id]
            - group.left
            + (if chain.is_back then 24 else 0)
        if index > 1 then
            table.insert(points, { x = at, y = top })
        end
        if index < #chain.ids then
            table.insert(points, { x = at, y = top + M.NODE_HEIGHT })
        end
    end
    local curves: { Curve } = {}
    for index = 1, #points - 1 do
        local start, finish = points[index], points[index + 1]
        if chain.is_back then
            start = points[#points + 1 - index]
            finish = points[#points - index]
        end
        local middle = (start.y + finish.y) / 2
        table.insert(curves, {
            start,
            { x = start.x, y = middle },
            { x = finish.x, y = middle },
            finish,
        })
    end
    return curves
end

--- O grafo: o canto de cima à esquerda de cada serviço e as curvas de cada
--- ligação.
function M.layout(model: Model): Layout
    local level = levels_of(model.order, targets_of(model))
    local groups: { Group } = {}
    local limit = MAX_ROW_WIDTH
    for _, ids in ipairs(groups_of(model)) do
        local members: Set = {}
        for _, id in ipairs(ids) do
            members[id] = true
        end
        local links: { Link } = {}
        for _, link in ipairs(model.links) do
            if members[link.from] then
                table.insert(links, link)
            end
        end
        local group = layout_group(ids, links, level)
        limit = math.max(limit, group.width)
        table.insert(groups, group)
    end

    local positions: { [string]: Point } = {}
    local drawn: { DrawnLink } = {}
    local x, y, tallest, width = M.PADDING, M.PADDING, 0, 0
    for _, group in ipairs(groups) do
        if x > M.PADDING and x + group.width > M.PADDING + limit then
            x = M.PADDING
            y += tallest + GROUP_GAP
            tallest = 0
        end
        for _, id in ipairs(group.ids) do
            positions[id] = {
                x = x + group.center[id] - group.left - M.NODE_WIDTH / 2,
                y = y + (group.rank_of[id] - 1) * (M.NODE_HEIGHT + LAYER_GAP),
            }
        end
        for _, chain in ipairs(group.chains) do
            table.insert(drawn, {
                from = chain.link.from,
                to = chain.link.to,
                is_used = chain.link.is_used,
                curves = curves_of(group, chain, x, y),
            })
        end
        tallest = math.max(tallest, group.height)
        width = math.max(width, x + group.width)
        x += group.width + GROUP_GAP
    end
    return {
        positions = positions,
        links = drawn,
        width = if #groups == 0 then 0 else width + M.PADDING + 24,
        height = if #groups == 0 then 0 else y + tallest + M.PADDING,
    }
end

local function at(curve: Curve, t: number): Point
    local u = 1 - t
    local a, b, c, d = u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t
    return {
        x = a * curve[1].x + b * curve[2].x + c * curve[3].x + d * curve[4].x,
        y = a * curve[1].y + b * curve[2].y + c * curve[3].y + d * curve[4].y,
    }
end

local DASHES = 14

--- O traço de uma ligação (`d` de um `path`): contínuo quando há uso,
--- tracejado quando há só acesso.
function M.line_path(link: DrawnLink): string
    local parts: { string } = {}
    for index, curve in ipairs(link.curves) do
        if link.is_used then
            if index == 1 then
                table.insert(
                    parts,
                    string.format("M%.1f %.1f", curve[1].x, curve[1].y)
                )
            end
            table.insert(
                parts,
                string.format(
                    "C%.1f %.1f %.1f %.1f %.1f %.1f",
                    curve[2].x,
                    curve[2].y,
                    curve[3].x,
                    curve[3].y,
                    curve[4].x,
                    curve[4].y
                )
            )
        else
            for dash = 0, DASHES - 1 do
                local a = at(curve, dash / DASHES)
                local b = at(curve, (dash + 0.55) / DASHES)
                table.insert(
                    parts,
                    string.format("M%.1f %.1f L%.1f %.1f", a.x, a.y, b.x, b.y)
                )
            end
        end
    end
    return table.concat(parts, " ")
end

--- A ponta da seta, encostada no serviço usado.
function M.arrow_path(link: DrawnLink): string
    local last = link.curves[#link.curves]
    local tip = last[4]
    local back = if last[1].y < tip.y then -9 else 9
    return string.format(
        "M%.1f %.1f L%.1f %.1f L%.1f %.1f Z",
        tip.x,
        tip.y,
        tip.x - 5,
        tip.y + back,
        tip.x + 5,
        tip.y + back
    )
end

return M
