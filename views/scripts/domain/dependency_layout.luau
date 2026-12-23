--!strict
-- domain/dependency_layout.luau — onde fica cada projeto no mapa de
-- dependências, e por onde passam as linhas. Conta pura: recebe o grafo do
-- daemon (`DependencyGraph`) e devolve colunas e traçados. A webui faz a mesma
-- conta (webui/dependency_layout.js); mudou aqui, muda lá.
--
-- À esquerda, os projetos de que os outros precisam; cada projeto fica uma
-- coluna à direita do último de que depende.

local Protocol = require("../types/protocol")

local M = {}

M.CARD_WIDTH = 210
M.CARD_HEIGHT = 62
M.COLUMN_GAP = 120
M.ROW_GAP = 22
M.PADDING = 20

-- Uma ligação entre dois projetos: `from` depende de `to`. `is_used` é falso
-- quando `from` só tem acesso, sem usar.
export type Link = { from: string, to: string, is_used: boolean }
export type Point = { x: number, y: number }

export type Layout = {
    -- Ids dos projetos por coluna, da esquerda para a direita.
    columns: { { string } },
    -- O canto de cima à esquerda de cada cartão.
    positions: { [string]: Point },
    links: { Link },
    -- Projetos sem ligação com outro.
    isolated: { string },
    width: number,
    height: number,
}

--- As ligações entre projetos diferentes, uma por par e sentido.
function M.links(edges: { Protocol.DependencyEdge }): { Link }
    local by_pair: { [string]: Link } = {}
    local list: { Link } = {}
    for _, edge in ipairs(edges) do
        if edge.from_project ~= edge.to_project then
            local pair = edge.from_project .. ">" .. edge.to_project
            if not by_pair[pair] then
                local link: Link = {
                    from = edge.from_project,
                    to = edge.to_project,
                    is_used = false,
                }
                by_pair[pair] = link
                table.insert(list, link)
            end
            if edge.kind ~= "Access" then
                by_pair[pair].is_used = true
            end
        end
    end
    return list
end

-- A coluna de cada projeto. Num ciclo, a ligação que o fecharia é ignorada na
-- conta (e desenhada do mesmo jeito).
local function levels(ids: { string }, links: { Link }): { [string]: number }
    local needs: { [string]: { string } } = {}
    for _, link in ipairs(links) do
        needs[link.from] = needs[link.from] or {}
        table.insert(needs[link.from], link.to)
    end
    local level: { [string]: number } = {}
    local visiting: { [string]: boolean } = {}
    local function visit(id: string): number
        if level[id] then
            return level[id]
        end
        visiting[id] = true
        local deepest = 0
        for _, target in ipairs(needs[id] or {}) do
            if not visiting[target] then
                deepest = math.max(deepest, visit(target) + 1)
            end
        end
        visiting[id] = nil
        level[id] = deepest
        return deepest
    end
    for _, id in ipairs(ids) do
        visit(id)
    end
    return level
end

-- Cada projeto perto dos de que depende: menos linhas se cruzam.
local function sort_columns(columns: { { string } }, links: { Link }): ()
    local row: { [string]: number } = {}
    for _, column in ipairs(columns) do
        local weight: { [string]: number } = {}
        for index, id in ipairs(column) do
            local sum, count = 0, 0
            for _, link in ipairs(links) do
                if link.from == id and row[link.to] then
                    sum += row[link.to]
                    count += 1
                end
            end
            -- O desempate mantém a ordem alfabética.
            weight[id] = (if count > 0 then sum / count else 0) + index / 1000
        end
        table.sort(column, function(left, right)
            return weight[left] < weight[right]
        end)
        for index, id in ipairs(column) do
            row[id] = index / #column
        end
    end
end

function M.layout(graph: Protocol.DependencyGraph): Layout
    local links = M.links(graph.edges)
    local is_linked: { [string]: boolean } = {}
    for _, link in ipairs(links) do
        is_linked[link.from] = true
        is_linked[link.to] = true
    end
    -- Item a item: `table.clone` recusa as listas que vêm do json.decode.
    local projects: { Protocol.DependencyProject } = {}
    for _, project in ipairs(graph.projects) do
        table.insert(projects, project)
    end
    table.sort(projects, function(left, right)
        local a, b = string.lower(left.name), string.lower(right.name)
        return if a == b then left.id < right.id else a < b
    end)
    local ids: { string } = {}
    local isolated: { string } = {}
    for _, project in ipairs(projects) do
        table.insert(
            if is_linked[project.id] then ids else isolated,
            project.id
        )
    end

    local level = levels(ids, links)
    local columns: { { string } } = {}
    for _, id in ipairs(ids) do
        while #columns <= level[id] do
            table.insert(columns, {})
        end
        table.insert(columns[level[id] + 1], id)
    end
    sort_columns(columns, links)

    local tallest = 0
    for _, column in ipairs(columns) do
        tallest = math.max(tallest, #column)
    end
    local step = M.CARD_HEIGHT + M.ROW_GAP
    local positions: { [string]: Point } = {}
    for index, column in ipairs(columns) do
        local offset = (tallest - #column) * step / 2
        for row, id in ipairs(column) do
            positions[id] = {
                x = M.PADDING + (index - 1) * (M.CARD_WIDTH + M.COLUMN_GAP),
                y = M.PADDING + offset + (row - 1) * step,
            }
        end
    end
    return {
        columns = columns,
        positions = positions,
        links = links,
        isolated = isolated,
        width = if #columns == 0
            then 0
            else 2 * M.PADDING
                + #columns * M.CARD_WIDTH
                + (#columns - 1) * M.COLUMN_GAP,
        height = if tallest == 0
            then 0
            else 2 * M.PADDING + tallest * step - M.ROW_GAP,
    }
end

-- Os quatro pontos da curva, do cartão que depende ao cartão usado. Uma
-- ligação que volta (ciclo) sai pelo outro lado e mais embaixo, para não cair
-- em cima da ida.
local function curve(layout: Layout, link: Link): { Point }?
    local from, to = layout.positions[link.from], layout.positions[link.to]
    if not from or not to then
        return nil
    end
    local is_back = from.x <= to.x
    local middle = M.CARD_HEIGHT / 2 + (if is_back then 14 else 0)
    local side = if is_back then 1 else -1
    local start = {
        x = from.x + (if is_back then M.CARD_WIDTH else 0),
        y = from.y + middle,
    }
    local finish = {
        x = to.x + (if is_back then 0 else M.CARD_WIDTH),
        y = to.y + middle,
    }
    local bend = math.max(40, math.abs(start.x - finish.x) / 2)
    return {
        start,
        { x = start.x + side * bend, y = start.y },
        { x = finish.x - side * bend, y = finish.y },
        finish,
    }
end

local function at(points: { Point }, t: number): Point
    local u = 1 - t
    local a, b, c, d = u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t
    return {
        x = a * points[1].x
            + b * points[2].x
            + c * points[3].x
            + d * points[4].x,
        y = a * points[1].y
            + b * points[2].y
            + c * points[3].y
            + d * points[4].y,
    }
end

local DASHES = 14

--- O traço de uma ligação (`d` de um `path`): contínuo quando há uso,
--- tracejado quando há só acesso.
function M.line_path(layout: Layout, link: Link): string
    local p = curve(layout, link)
    if not p then
        return ""
    end
    if link.is_used then
        return string.format(
            "M%.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f",
            p[1].x,
            p[1].y,
            p[2].x,
            p[2].y,
            p[3].x,
            p[3].y,
            p[4].x,
            p[4].y
        )
    end
    local parts = {}
    for dash = 0, DASHES - 1 do
        local a = at(p, dash / DASHES)
        local b = at(p, (dash + 0.55) / DASHES)
        table.insert(
            parts,
            string.format("M%.1f %.1f L%.1f %.1f", a.x, a.y, b.x, b.y)
        )
    end
    return table.concat(parts, " ")
end

--- A ponta da seta, encostada no projeto usado.
function M.arrow_path(layout: Layout, link: Link): string
    local p = curve(layout, link)
    if not p then
        return ""
    end
    local tip = p[4]
    local back = if p[3].x > tip.x then 9 else -9
    return string.format(
        "M%.1f %.1f L%.1f %.1f L%.1f %.1f Z",
        tip.x,
        tip.y,
        tip.x + back,
        tip.y - 5,
        tip.x + back,
        tip.y + 5
    )
end

return M
