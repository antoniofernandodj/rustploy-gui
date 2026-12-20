--!nonstrict
-- A grade do Explorador e da área de trabalho: onde os itens ficam, quem é
-- empurrado numa colisão e o que se lê do formato antigo.

local Grid = require("presentation/grid_layout")

local function icon(key)
    return { key = key, width = 1, height = 1 }
end

local function cell(column, row)
    return { column = column, row = row }
end

-- "a=1,1 b=2,1", na ordem da lista.
local function shown(blocks, positions)
    local out = {}
    for _, block in blocks do
        local at = positions[block.key]
        table.insert(out, `{block.key}={at.column},{at.row}`)
    end
    return table.concat(out, " ")
end

--- sem nada gravado, a ordem de leitura
function test_place__ordem_de_leitura()
    local blocks = { icon("a"), icon("b"), icon("c") }
    assert_eq(shown(blocks, Grid.place(blocks, {}, 2)), "a=1,1 b=2,1 c=1,2")
end

--- quem tem lugar gravado fica nele e os novos ocupam o que sobra
function test_place__respeita_o_gravado()
    local blocks = { icon("a"), icon("b"), icon("c") }
    assert_eq(
        shown(blocks, Grid.place(blocks, { c = cell(1, 1) }, 3)),
        "a=2,1 b=3,1 c=1,1"
    )
end

--- a janela encolheu: o que não cabe vai para uma célula livre, sem cair em
--- cima de ninguém
function test_place__janela_menor()
    local blocks = { icon("a"), icon("b"), icon("c") }
    local saved = { a = cell(1, 1), b = cell(5, 1), c = cell(2, 1) }
    assert_eq(shown(blocks, Grid.place(blocks, saved, 2)), "a=1,1 b=1,2 c=2,1")
end

--- um bloco mais largo que a grade ocupa a largura toda
function test_place__bloco_maior_que_a_grade()
    local blocks = { { key = "w", width = 4, height = 2 }, icon("a") }
    assert_eq(shown(blocks, Grid.place(blocks, {}, 3)), "w=1,1 a=1,3")
end

--- soltar numa célula livre não mexe em mais ninguém
function test_drop__celula_livre()
    local blocks = { icon("a"), icon("b") }
    local now = { a = cell(1, 1), b = cell(2, 1) }
    assert_eq(
        shown(blocks, Grid.drop(blocks, now, "a", cell(4, 3), 5)),
        "a=4,3 b=2,1"
    )
end

--- soltar em cima de outro empurra a cadeia até a primeira célula livre
function test_drop__empurra_a_cadeia()
    local blocks = { icon("a"), icon("b"), icon("c"), icon("d") }
    local now =
        { a = cell(1, 2), b = cell(1, 1), c = cell(2, 1), d = cell(4, 1) }
    assert_eq(
        shown(blocks, Grid.drop(blocks, now, "a", cell(1, 1), 4)),
        "a=1,1 b=2,1 c=3,1 d=4,1"
    )
end

--- no fim da linha, o empurrão continua na de baixo
function test_drop__vira_a_linha()
    local blocks = { icon("a"), icon("b"), icon("c") }
    local now = { a = cell(1, 3), b = cell(2, 1), c = cell(1, 2) }
    assert_eq(
        shown(blocks, Grid.drop(blocks, now, "a", cell(2, 1), 2)),
        "a=2,1 b=1,2 c=2,2"
    )
end

--- um widget solto sobre vários atalhos empurra todos, sem sobreposição
function test_drop__widget_empurra_varios()
    local blocks = {
        { key = "w", width = 2, height = 2 },
        icon("a"),
        icon("b"),
        icon("c"),
    }
    local now =
        { w = cell(3, 1), a = cell(1, 1), b = cell(2, 1), c = cell(1, 2) }
    local after = Grid.drop(blocks, now, "w", cell(1, 1), 4)
    assert_eq(shown(blocks, after), "w=1,1 a=3,1 b=4,1 c=3,2")
    -- e nada se sobrepõe: normalizar não muda nada
    assert_eq(
        shown(blocks, Grid.place(blocks, after, 4)),
        shown(blocks, after)
    )
end

--- um atalho não empurra um widget: pula por cima dele
function test_drop__atalho_pula_o_widget()
    local blocks = {
        { key = "w", width = 2, height = 1 },
        icon("a"),
        icon("b"),
    }
    local now = { w = cell(2, 1), a = cell(1, 1), b = cell(4, 1) }
    assert_eq(
        shown(blocks, Grid.drop(blocks, now, "b", cell(1, 1), 4)),
        "w=2,1 a=4,1 b=1,1"
    )
end

--- soltar fora da largura encosta na última coluna que cabe
function test_drop__encosta_na_borda()
    local blocks = { { key = "w", width = 3, height = 1 } }
    local after = Grid.drop(blocks, { w = cell(1, 1) }, "w", cell(9, 2), 4)
    assert_eq(shown(blocks, after), "w=2,2")
end

--- o layout antigo guardava a posição corrida: vira coluna e linha
function test_read__formato_antigo()
    local blocks = { icon("a"), icon("b"), icon("c") }
    assert_eq(
        shown(blocks, Grid.read({ a = 1, b = 7, c = 8 }, 7)),
        "a=1,1 b=7,1 c=1,2"
    )
end

--- lixo no storage não vira posição
function test_read__ignora_invalidos()
    local read = Grid.read({
        a = { column = 0, row = 1 },
        b = "x",
        c = { column = 2 },
        d = { column = 2, row = 3 },
    })
    assert_nil(read.a)
    assert_nil(read.b)
    assert_nil(read.c)
    assert_eq(read.d.row, 3)
    assert_nil(next(Grid.read("nada")))
end
