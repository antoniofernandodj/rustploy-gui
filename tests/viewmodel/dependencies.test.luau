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
    vm:call("pick_project", "p_loja")
    assert_eq(vm:get("selected_name"), "loja")
    assert_eq(lista(vm, "needs")[1].from, "api")
    assert_eq(lista(vm, "needs")[1].to, "Infra › pg")
    assert_eq(#lista(vm, "used_by"), 0)
    assert_eq(lista(vm, "inside")[1].from, "worker")
    vm:call("pick_project", "p_infra")
    assert_eq(lista(vm, "used_by")[1].from, "loja › api")
    vm:call("pick_project", "p_infra")
    assert_eq(vm:get("selected_name"), "")
end

--- um daemon anterior não conhece o comando: a tela diz o que fazer
function test_daemon_antigo()
    local _, vm = tela_mapa(
        [[return false, "unknown variant `DependencyGraph`, expected one of"]]
    )
    assert_has(vm:get("load_problem"), "update it to see the map")
end
