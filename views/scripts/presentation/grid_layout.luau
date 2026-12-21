--!strict
-- presentation/grid_layout.luau — onde cada item fica numa grade de células
-- (a pasta do Explorador e a área de trabalho). A `surface` do glacier-ui
-- desenha e avisa onde um item foi solto; a colisão se resolve aqui. Função
-- pura: quem lê e grava o `storage` são os handlers.

local M = {}

--- Um item e quantas células ele ocupa.
export type Block = { key: string, width: number, height: number }
--- O canto de cima à esquerda, a partir de 1.
export type Cell = { column: number, row: number }
export type Positions = { [string]: Cell }
--- O que a `surface` avisa quando um item é solto noutra célula: o item, a
--- célula, quantas colunas a grade tem e onde cada um está agora.
export type Move = {
    key: string,
    -- Quem foi arrastado junto (glacier-ui 0.192): só `key`, fora de um grupo.
    keys: { string }?,
    column: number,
    row: number,
    columns: number,
    order: { string },
    positions: Positions,
}

local function overlaps(
    block: Block,
    at: Cell,
    other: Block,
    other_at: Cell
): boolean
    return at.column < other_at.column + other.width
        and other_at.column < at.column + block.width
        and at.row < other_at.row + other.height
        and other_at.row < at.row + block.height
end

-- A largura que um item ocupa de fato: um maior que a grade fica com ela
-- inteira.
local function fit(block: Block, columns: number): Block
    return {
        key = block.key,
        width = math.clamp(block.width, 1, columns),
        height = math.max(block.height, 1),
    }
end

-- Uma célula gravada à mão ou por uma versão antiga pode não ser célula.
local function valid(cell: unknown): Cell?
    if type(cell) ~= "table" then
        return nil
    end
    local fields = cell :: { [string]: unknown }
    local column, row = fields.column, fields.row
    if type(column) ~= "number" or type(row) ~= "number" then
        return nil
    end
    if column < 1 or row < 1 then
        return nil
    end
    return { column = math.floor(column), row = math.floor(row) }
end

local function next_cell(at: Cell, block: Block, columns: number): Cell
    if at.column + block.width <= columns then
        return { column = at.column + 1, row = at.row }
    end
    return { column = 1, row = at.row + 1 }
end

type Placed = { block: Block, at: Cell }

local function is_free(block: Block, at: Cell, placed: { Placed }): boolean
    for _, other in ipairs(placed) do
        if overlaps(block, at, other.block, other.at) then
            return false
        end
    end
    return true
end

-- A primeira célula livre na ordem de leitura, a partir de `from`.
local function first_free(
    block: Block,
    from: Cell,
    columns: number,
    placed: { Placed }
): Cell
    local at = from
    while at.column + block.width - 1 > columns do
        at = next_cell(at, block, columns)
    end
    while not is_free(block, at, placed) do
        at = next_cell(at, block, columns)
    end
    return at
end

--- Põe todos na grade, sem ninguém em cima de ninguém: quem tem uma célula
--- gravada que cabe fica nela; os demais vão para a primeira livre, na ordem
--- da lista.
function M.place(
    blocks: { Block },
    saved: Positions,
    columns: number
): Positions
    local placed: { Placed } = {}
    local out: Positions = {}
    local waiting: { Block } = {}
    for _, original in ipairs(blocks) do
        local block = fit(original, columns)
        local at = valid(saved[block.key])
        if
            at
            and at.column + block.width - 1 <= columns
            and is_free(block, at, placed)
        then
            table.insert(placed, { block = block, at = at })
            out[block.key] = at
        else
            table.insert(waiting, block)
        end
    end
    for _, block in ipairs(waiting) do
        local at = first_free(block, { column = 1, row = 1 }, columns, placed)
        table.insert(placed, { block = block, at = at })
        out[block.key] = at
    end
    return out
end

-- O próximo lugar de um item empurrado: adiante de onde ele está, fora dos
-- que já se acomodaram e sem empurrar um bloco maior que ele.
local function pushed_to(
    block: Block,
    from: Cell,
    columns: number,
    settled: { Placed },
    resting: { [string]: Placed }
): Cell
    local barriers = table.clone(settled)
    for _, other in pairs(resting) do
        local bigger = other.block.width * other.block.height
            > block.width * block.height
        if bigger and other.block.key ~= block.key then
            table.insert(barriers, other)
        end
    end
    return first_free(
        block,
        next_cell(from, block, columns),
        columns,
        barriers
    )
end

-- Põe cada item de `targets` na célula pedida; quem estava ali vai para a
-- célula seguinte, à direita e depois na linha de baixo, e empurra quem
-- encontrar do mesmo jeito, até uma célula livre.
local function drop_all(
    blocks: { Block },
    positions: Positions,
    targets: Positions,
    columns: number
): Positions
    local now = M.place(blocks, positions, columns)
    local resting: { [string]: Placed } = {}
    local settled: { Placed } = {}
    local out: Positions = {}
    for _, original in ipairs(blocks) do
        local block = fit(original, columns)
        local target = targets[block.key]
        if target then
            local last = math.max(columns - block.width + 1, 1)
            local at = {
                column = math.clamp(target.column, 1, last),
                row = math.max(target.row, 1),
            }
            table.insert(settled, { block = block, at = at })
            out[block.key] = at
        else
            resting[block.key] = { block = block, at = now[block.key] }
        end
    end
    if #settled == 0 then
        return now
    end
    -- Cada volta acomoda quem bate no último que se acomodou; um item entra
    -- em `settled` uma vez só, então isto termina.
    local position = 1
    while position <= #settled do
        local mover = settled[position]
        for _, original in ipairs(blocks) do
            local hit = resting[original.key]
            if hit and overlaps(mover.block, mover.at, hit.block, hit.at) then
                resting[original.key] = nil
                local at =
                    pushed_to(hit.block, hit.at, columns, settled, resting)
                table.insert(settled, { block = hit.block, at = at })
                out[original.key] = at
            end
        end
        position += 1
    end
    for other_key, other in pairs(resting) do
        out[other_key] = other.at
    end
    return out
end

--- Solta `key` em `target`. `positions` diz onde cada um está agora.
function M.drop(
    blocks: { Block },
    positions: Positions,
    key: string,
    target: Cell,
    columns: number
): Positions
    return drop_all(blocks, positions, { [key] = target }, columns)
end

--- O que a `surface` avisou: o item solto e, num arrasto em grupo, os demais
--- de `keys`, todos andando o mesmo tanto que ele.
function M.drop_move(blocks: { Block }, move: Move): Positions
    local positions = M.read(move.positions)
    local columns = math.max(move.columns, 1)
    local held = positions[move.key]
    local targets: Positions =
        { [move.key] = { column = move.column, row = move.row } }
    if held then
        for _, key in ipairs(move.keys or {}) do
            local from = positions[key]
            if from and key ~= move.key then
                targets[key] = {
                    column = from.column + move.column - held.column,
                    row = from.row + move.row - held.row,
                }
            end
        end
    end
    return drop_all(blocks, positions, targets, columns)
end

--- As posições que se leem do `storage`: só as células válidas. Um número é
--- a posição corrida da área de trabalho antiga, numa grade de
--- `legacy_columns`.
function M.read(saved: unknown, legacy_columns: number?): Positions
    local out: Positions = {}
    if type(saved) ~= "table" then
        return out
    end
    for key, value in pairs(saved :: { [unknown]: unknown }) do
        if type(key) == "string" then
            local cell = valid(value)
            if cell then
                out[key] = cell
            elseif type(value) == "number" and value >= 1 then
                local columns = legacy_columns or 1
                local index = math.floor(value) - 1
                out[key] = {
                    column = index % columns + 1,
                    row = index // columns + 1,
                }
            end
        end
    end
    return out
end

return M
