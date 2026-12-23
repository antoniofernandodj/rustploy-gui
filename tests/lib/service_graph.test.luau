--!nonstrict
-- As dependências serviço por serviço: a árvore e o grafo. A webui faz a mesma
-- conta (webui/service_graph.js).

local ServiceGraph = require("domain/service_graph")

-- `edges`: { de, para, tipo }; "projeto/serviço", ou só "projeto" no acesso.
local function model(edges, extra)
    local projects, by_name = {}, {}
    local function service(path)
        local owner, name = string.match(path, "^([^/]+)/?(.*)$")
        if not by_name[owner] then
            by_name[owner] = {
                id = owner,
                name = owner,
                infra_host = false,
                services = json.array({}),
            }
            table.insert(projects, by_name[owner])
        end
        if name == "" then
            return owner, nil
        end
        for _, known in ipairs(by_name[owner].services) do
            if known.id == path then
                return owner, path
            end
        end
        table.insert(
            by_name[owner].services,
            { id = path, name = name, is_running = true }
        )
        return owner, path
    end
    local list = {}
    for _, edge in edges do
        local from_project, from_service = service(edge[1])
        local to_project, to_service = service(edge[2])
        table.insert(list, {
            from_project = from_project,
            from_service = from_service,
            to_project = to_project,
            to_service = to_service,
            kind = edge[3] or "DependsOn",
        })
    end
    for _, path in extra or {} do
        service(path)
    end
    return ServiceGraph.build {
        projects = json.array(projects),
        edges = json.array(list),
    }
end

local function drawn(rows)
    local out = {}
    for _, row in rows do
        local text = string.rep("  ", row.depth) .. row.name
        if row.project_name ~= "" then
            text ..= " (" .. row.project_name .. ")"
        end
        if row.via ~= "" then
            text ..= " via " .. row.via
        end
        if row.is_cycle then
            text ..= " ciclo"
        end
        if row.has_children and not row.is_open then
            text ..= " +"
        end
        table.insert(out, text)
    end
    return table.concat(out, "\n")
end

local LOJA = {
    { "loja/web", "loja/api" },
    { "loja/web", "loja/db" },
    { "loja/api", "loja/db" },
}

--- web é a raiz, cai para api e depois para db; a ligação direta continua, com
--- o aviso
function test_arvore()
    local rows = ServiceGraph.tree(model(LOJA), "", {})
    assert_eq(drawn(rows), "loja\n  web\n    api\n      db\n    db via api")
end

--- fechar um ramo esconde o que está embaixo, e só naquele lugar
function test_fechar_um_ramo()
    local rows = ServiceGraph.tree(
        model(LOJA),
        "",
        { ["folder:loja/loja/web"] = false }
    )
    assert_eq(drawn(rows), "loja\n  web +")
end

--- um ramo que já apareceu aberto na pasta nasce fechado
function test_ramo_repetido_nasce_fechado()
    local rows = ServiceGraph.tree(
        model {
            { "loja/api", "loja/db" },
            { "loja/web", "loja/api" },
            { "loja/worker", "loja/api" },
        },
        "",
        {}
    )
    assert_eq(
        drawn(rows),
        "loja\n  web\n    api\n      db\n  worker\n    api +"
    )
end

--- um ciclo não tem raiz: começa no primeiro e para na volta
function test_ciclo()
    local cycle = model {
        { "loja/a", "loja/b" },
        { "loja/b", "loja/a" },
    }
    assert_eq(
        drawn(ServiceGraph.tree(cycle, "", {})),
        "loja\n  a\n    b\n      a ciclo"
    )
    local layout = ServiceGraph.layout(cycle)
    assert_eq(#layout.links, 2)
    assert_ne(
        ServiceGraph.line_path(layout.links[1]),
        ServiceGraph.line_path(layout.links[2])
    )
end

--- o serviço de outro projeto diz de qual é, e quem só tem acesso mostra o
--- servidor direto na pasta
function test_entre_projetos()
    local shared = model({
        { "loja/api", "dados/pg", "Uses" },
        { "loja/api", "dados/pg", "Link" },
        { "blog", "dados/pg", "Access" },
    }, { "loja/solto" })
    local rows = ServiceGraph.tree(shared, "", {})
    assert_eq(
        drawn(rows),
        "blog\n  pg (dados)\ndados\n  pg\nloja\n  api\n    pg (dados)"
    )
    assert_eq(rows[2].is_used, false)
    assert_eq(table.concat(rows[7].kinds, ","), "Uses,Link")
    assert_eq(shared.unlinked, 1)
    assert_eq(#ServiceGraph.tree(shared, "loja", {}), 3)
    assert_eq(#ServiceGraph.only_project(shared, "loja").order, 2)
end

--- no grafo cada serviço aparece uma vez, e quem usa fica acima do usado
function test_grafo()
    local layout = ServiceGraph.layout(model(LOJA))
    local at = layout.positions
    assert_true(at["loja/web"].y < at["loja/api"].y)
    assert_true(at["loja/api"].y < at["loja/db"].y)
    assert_eq(#layout.links, 3)
    -- web → db pula a camada de api: passa ao lado do cartão, não por trás.
    for _, link in layout.links do
        if link.from == "loja/web" and link.to == "loja/db" then
            assert_eq(#link.curves, 3)
            local lane = link.curves[2][1].x
            local left = at["loja/api"].x
            assert_true(lane < left or lane > left + ServiceGraph.NODE_WIDTH)
        end
    end
end

--- nenhum cartão cai em cima de outro, mesmo com muitos serviços
function test_sem_sobreposicao()
    local edges = {}
    for index = 1, 40 do
        local target = (index * 7) % 13 + 41
        table.insert(edges, { "p/s" .. index, "p/s" .. target })
        table.insert(
            edges,
            { "p/s" .. index, "p/s" .. ((index * 3) % 9 + 60) }
        )
        table.insert(edges, { "q/s" .. index, "q/t" .. index % 20 })
    end
    local layout = ServiceGraph.layout(model(edges))
    local cards = {}
    for id, position in layout.positions do
        table.insert(cards, { id = id, x = position.x, y = position.y })
    end
    for i, one in cards do
        assert_true(one.x + ServiceGraph.NODE_WIDTH <= layout.width)
        for j = i + 1, #cards do
            local other = cards[j]
            local is_apart = math.abs(one.x - other.x)
                    >= ServiceGraph.NODE_WIDTH - 0.01
                or math.abs(one.y - other.y) >= ServiceGraph.NODE_HEIGHT
            assert_true(is_apart, one.id .. " sobre " .. other.id)
        end
    end
end

--- sem ligação nenhuma não há o que desenhar
function test_vazio()
    local empty = model({}, { "loja/web" })
    assert_eq(#ServiceGraph.tree(empty, "", {}), 0)
    assert_eq(ServiceGraph.layout(empty).width, 0)
    assert_eq(empty.unlinked, 1)
end
