--!nonstrict
-- A conta do mapa de dependências: colunas, posições e traços. Os mesmos casos
-- estão no teste da webui (dependency_layout.js).

local Layout = require("domain/dependency_layout")

local function graph(edges, extra)
    local names = { "blog", "infra", "loja", "solto" }
    local projects = {}
    for _, name in names do
        table.insert(projects, { id = name, name = name, services = {} })
    end
    for _, name in extra or {} do
        table.insert(projects, { id = name, name = name, services = {} })
    end
    local list = {}
    for _, edge in edges do
        table.insert(list, {
            from_project = edge[1],
            to_project = edge[2],
            to_service = "s",
            kind = edge[3] or "Uses",
        })
    end
    -- Como chegam do daemon: listas do json.decode, que não aceitam
    -- `table.clone`.
    return {
        projects = json.array(projects),
        edges = json.array(list),
    }
end

local function columns(layout)
    local out = {}
    for _, column in layout.columns do
        table.insert(out, table.concat(column, ","))
    end
    return table.concat(out, " | ")
end

--- quem é usado fica à esquerda, e quem não se liga a ninguém sai do mapa
function test_o_usado_fica_a_esquerda()
    local layout = Layout.layout(graph {
        { "blog", "infra" },
        { "loja", "infra" },
        { "loja", "blog" },
    })
    assert_eq(columns(layout), "infra | blog | loja")
    assert_eq(table.concat(layout.isolated, ","), "solto")
    assert_true(layout.positions.infra.x < layout.positions.blog.x)
end

--- várias ligações entre os mesmos projetos viram uma linha; basta uma de uso
--- para ela ser contínua
function test_uma_linha_por_par()
    local links = Layout.links(graph({
        { "blog", "infra", "Access" },
        { "blog", "infra", "Uses" },
        { "loja", "infra", "Access" },
        { "loja", "loja", "DependsOn" },
    }).edges)
    assert_eq(#links, 2)
    assert_true(links[1].is_used)
    assert_false(links[2].is_used)
end

--- um ciclo não trava, e as duas linhas não ficam uma em cima da outra
function test_ciclo()
    local layout = Layout.layout(graph {
        { "blog", "loja" },
        { "loja", "blog" },
    })
    assert_eq(#layout.columns, 2)
    assert_ne(
        Layout.line_path(layout, layout.links[1]),
        Layout.line_path(layout, layout.links[2])
    )
end

--- só acesso é tracejado: vários traços no lugar de uma curva
function test_so_acesso_e_tracejado()
    local layout = Layout.layout(graph {
        { "blog", "infra", "Access" },
        { "loja", "infra", "Link" },
    })
    local dashed = Layout.line_path(layout, layout.links[1])
    local solid = Layout.line_path(layout, layout.links[2])
    assert_has(dashed, " L")
    assert_has(solid, " C")
end

--- sem ligação nenhuma, o mapa não tem tamanho
function test_sem_ligacoes()
    local layout = Layout.layout(graph {})
    assert_eq(layout.width, 0)
    assert_eq(layout.height, 0)
    assert_eq(#layout.isolated, 4)
end
