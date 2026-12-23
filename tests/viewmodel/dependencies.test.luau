--!nonstrict
-- O mapa de dependências (views/home/dependencies): o grafo do daemon vira
-- cartões e linhas, e escolher um projeto mostra as ligações dele.

local component = require("stores_de_tela").wrap(component)

local function tela_mapa(resposta)
    local tela = component("views/app.gv", { access_key = "x" })
    tela:call("init")
    tela:eval([[
        require("infra/state").api = {
            rpc_checked = function(_, comando)
                ]] .. resposta .. [[
            end,
        }
    ]])
    tela:set("screen", "shell")
    tela:set("view", "dependencies")
    return tela, tela:vm("HomeDependencies")
end

local GRAFO = [[
    return true, { DependencyGraph = {
        projects = {
            { id = "p_loja", name = "loja", infra_host = false, services = {
                { id = "s_api", name = "api", is_running = true },
                { id = "s_wk", name = "worker", is_running = false },
            } },
            { id = "p_infra", name = "Infra", infra_host = true, services = {
                { id = "s_pg", name = "pg", is_running = true },
            } },
            { id = "p_solto", name = "solto", infra_host = false,
                services = json.array({}) },
        },
        edges = {
            { from_project = "p_loja", from_service = "s_api",
                to_project = "p_infra", to_service = "s_pg", kind = "Uses" },
            { from_project = "p_loja", from_service = "s_wk",
                to_project = "p_loja", to_service = "s_api",
                kind = "DependsOn" },
        },
    } }
]]

local function lista(vm, chave)
    local valor = vm:get(chave)
    return if type(valor) == "string" then json.decode(valor) else valor
end

--- os ligados viram cartões no mapa; o solto vai para a lista de baixo
function test_mapa()
    local _, vm = tela_mapa(GRAFO)
    assert_eq(#lista(vm, "cards"), 2)
    assert_eq(lista(vm, "isolated")[1].name, "solto")
    assert_ne(vm:get("lines"), "")
end

--- escolher um projeto mostra de que ele depende, serviço por serviço, e
--- escolher de novo solta
function test_escolher()
    local _, vm = tela_mapa(GRAFO)
    vm:call("pick_card", "p_loja")
    assert_eq(vm:get("selected_name"), "loja")
    assert_eq(lista(vm, "needs")[1].from, "api")
    assert_eq(lista(vm, "needs")[1].to, "Infra › pg")
    assert_eq(#lista(vm, "used_by"), 0)
    assert_eq(lista(vm, "inside")[1].from, "worker")
    vm:call("pick_card", "p_infra")
    assert_eq(lista(vm, "used_by")[1].from, "loja › api")
    vm:call("pick_card", "p_infra")
    assert_eq(vm:get("selected_name"), "")
end

--- um daemon anterior não conhece o comando: a tela diz o que fazer
function test_daemon_antigo()
    local _, vm = tela_mapa(
        [[return false, "unknown variant `DependencyGraph`, expected one of"]]
    )
    assert_has(vm:get("load_problem"), "update it to see the map")
end

-- web usa api e db, e api também usa db.
local LOJA = [[
    return true, { DependencyGraph = {
        projects = {
            { id = "p_loja", name = "loja", infra_host = false, services = {
                { id = "s_web", name = "web", is_running = true },
                { id = "s_api", name = "api", is_running = true },
                { id = "s_db", name = "db", is_running = false },
                { id = "s_solto", name = "solto", is_running = true },
            } },
            { id = "p_blog", name = "blog", infra_host = false,
                services = json.array({}) },
        },
        edges = {
            { from_project = "p_loja", from_service = "s_web",
                to_project = "p_loja", to_service = "s_api",
                kind = "DependsOn" },
            { from_project = "p_loja", from_service = "s_web",
                to_project = "p_loja", to_service = "s_db",
                kind = "DependsOn" },
            { from_project = "p_loja", from_service = "s_api",
                to_project = "p_loja", to_service = "s_db",
                kind = "Link" },
        },
    } }
]]

local function nomes(linhas)
    local out = {}
    for _, linha in ipairs(linhas) do
        table.insert(out, linha.name)
    end
    return table.concat(out, ",")
end

--- a tela abre na plana; a árvore mostra web, api e db um abaixo do outro
function test_arvore()
    local tela, vm = tela_mapa(LOJA)
    assert_eq(vm:get("display"), "flat")
    vm:call("show", "tree")
    local linhas = lista(vm, "branches")
    assert_eq(nomes(linhas), "loja,web,api,db,db")
    assert_true(linhas[4].indent > linhas[3].indent)
    assert_has(linhas[5].detail, "also via api")
    assert_has(vm:get("unlinked"), "1")
    tela:render()
    local textos = table.concat(tela:texts(), "\n")
    assert_has(textos, "declared dependency · also via api")

    -- A pasta e a seta fecham e abrem; o nome escolhe o serviço.
    vm:call("toggle_branch", linhas[3].id)
    assert_eq(nomes(lista(vm, "branches")), "loja,web,api,db")
    vm:call("toggle_branch", linhas[3].id)
    vm:call("pick_branch", linhas[1].id)
    assert_eq(nomes(lista(vm, "branches")), "loja")
    vm:call("pick_branch", linhas[1].id)
    vm:call("pick_branch", linhas[3].id)
    assert_eq(vm:get("selected_name"), "api")
    assert_eq(lista(vm, "used_by")[1].from, "web")
    assert_eq(lista(vm, "needs")[1].reason, "link")
end

--- no grafo db aparece uma vez, com as duas setas chegando nele; o filtro de
--- um projeto sem ligação esvazia o desenho
function test_grafo()
    local tela, vm = tela_mapa(LOJA)
    vm:call("show", "graph")
    assert_eq(#lista(vm, "cards"), 3)
    vm:call("pick_card", "s_db")
    assert_eq(#lista(vm, "used_by"), 2)
    assert_ne(vm:get("strong_arrows"), "")
    assert_ne(vm:get("faint_lines"), "")
    vm:call("clear_selection")
    assert_eq(vm:get("selected_name"), "")
    tela:render()
    vm:call("filter_project", "p_blog")
    assert_eq(vm:get("map_width"), 0)
    vm:call("filter_project", "")
    assert_eq(#lista(vm, "cards"), 3)
end

--- a exibição escolhida continua depois de os dados mudarem
function test_exibicao_continua()
    local _, vm = tela_mapa(LOJA)
    vm:call("show", "graph")
    vm:call("refresh")
    assert_eq(vm:get("display"), "graph")
    vm:call("show", "flat")
    assert_eq(#lista(vm, "isolated"), 2)
end
