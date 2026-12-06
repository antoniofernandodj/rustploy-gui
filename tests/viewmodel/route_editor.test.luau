--!nonstrict
-- O editor de rota própria do Ingress (views/home/route_editor.vm.luau): o estado
-- nasce da rota recebida, as linhas de caminho são lista do ViewModel e a rota
-- só vai para o daemon ao salvar.

local ROTA = {
    id = "rt_1", project_id = "prj_1", domain = "app.com", tls = true,
    action = { Forward = { rules = {
        { path_prefix = "/", service_id = "svc_a", port = 8080, strip_prefix = false },
        { path_prefix = "/api", service_id = "svc_b", strip_prefix = true },
    } } },
    basic_auth = { user = "ana" },
}

local function tela_rotas(rota)
    local tela = component("views/app.gv", { access_key = "x" })
    tela:call("init")
    for k, v in
        {
            screen = "shell",
            view = "ingress",
            ingress_tab = "custom",
            custom_routes_count = 1,
            route_editor_open = true,
            route_editor_title = "Editar rota",
            route_editor_route = if rota then json.encode(rota) else "",
            route_project_options = json.encode({ { id = "prj_1", name = "um" }, { id = "prj_2", name = "dois" } }),
            route_service_all = json.encode({
                { id = "svc_a", name = "a", project_id = "prj_1" },
                { id = "svc_b", name = "b", project_id = "prj_1" },
                { id = "svc_c", name = "c", project_id = "prj_2" },
            }),
        }
    do
        tela:set(k, v)
    end
    tela:eval([[
        local State = require("state")
        require("handlers/routes").load = function() end
        State.enviados = {}
        State.recusa = false
        State.api = {
            rpc_checked = function(_, command)
                if State.recusa then return false, "domínio em uso" end
                table.insert(State.enviados, json.encode(command.RouteSave.route))
                return true, {}
            end,
        }
    ]])
    return tela
end

local function aba(tela)
    return tela:vm("RouteEditor")
end

local function enviada(tela)
    tela:eval([[ local e = require("state").enviados; ctx.ultima = e[#e] or "" ]])
    local texto = tela:get("ultima")
    return if texto == "" then nil else json.decode(texto)
end

function test_editar_parte_da_rota_recebida()
    local vm = aba(tela_rotas(ROTA))
    assert_eq(vm:get("domain"), "app.com")
    assert_eq(vm:get("project_id"), "prj_1")
    assert_eq(#vm:get("rules"), 2)
    assert_eq(vm:get("auth_enabled"), true)
    assert_eq(vm:get("had_password"), true)
    assert_eq(vm:get("auth_password"), "")
end

function test_rota_nova_nasce_com_uma_linha_e_o_primeiro_projeto()
    local vm = aba(tela_rotas(nil))
    assert_eq(vm:get("project_id"), "prj_1")
    assert_eq(#vm:get("rules"), 1)
    assert_eq(vm:get("rules")[1].path_prefix, "/")
    assert_eq(vm:get("tls"), true)
end

function test_so_os_servicos_do_projeto_escolhido()
    local vm = aba(tela_rotas(ROTA))
    assert_eq(#vm:get("service_options"), 2)
    vm:call("pick_project", "prj_2")
    assert_eq(#vm:get("service_options"), 1)
    assert_eq(vm:get("rules")[1].service_id, "")
end

function test_linhas_de_caminho_acrescentar_editar_remover()
    local vm = aba(tela_rotas(ROTA))
    vm:call("add_rule")
    local rules = vm:get("rules")
    assert_eq(#rules, 3)
    vm:call("set_rule", rules[3].id, "path_prefix", "/novo")
    assert_eq(vm:get("rules")[3].path_prefix, "/novo")
    vm:call("remove_rule", rules[1].id)
    assert_eq(#vm:get("rules"), 2)
    assert_eq(vm:get("rules")[1].path_prefix, "/api")
end

function test_a_ultima_linha_nao_sai()
    local vm = aba(tela_rotas(nil))
    vm:call("remove_rule", vm:get("rules")[1].id)
    assert_eq(#vm:get("rules"), 1)
    assert_eq(vm:get("can_remove_rule"), false)
end

function test_salvar_envia_a_rota_e_senha_vazia_mantem_a_gravada()
    local tela = tela_rotas(ROTA)
    local vm = aba(tela)
    vm:set("domain", "  novo.com ")
    vm:call("set_rule", vm:get("rules")[2].id, "port", "9000")
    vm:call("save")
    local rota = enviada(tela)
    assert_eq(rota.id, "rt_1")
    assert_eq(rota.domain, "novo.com")
    assert_eq(rota.action.Forward.rules[2].port, 9000)
    assert_eq(rota.action.Forward.rules[1].port, 8080)
    assert_eq(rota.basic_auth.user, "ana")
    assert_nil(rota.basic_auth.password)
end

function test_redirect_envia_o_destino()
    local tela = tela_rotas(nil)
    local vm = aba(tela)
    vm:set("domain", "velho.com")
    vm:call("pick_mode", "redirect")
    vm:set("to", "https://novo.com")
    vm:call("save")
    local rota = enviada(tela)
    assert_eq(rota.action.Redirect.to, "https://novo.com")
    assert_eq(rota.action.Redirect.permanent, true)
    assert_nil(rota.action.Forward)
end

function test_recusa_do_daemon_mostra_o_erro_e_mantem_o_editor()
    local tela = tela_rotas(ROTA)
    tela:eval([[ require("state").recusa = true ]])
    local vm = aba(tela)
    vm:call("save")
    assert_eq(vm:get("problem"), "domínio em uso")
    assert_eq(tela:get("route_editor_open"), "true")
end

function test_gravar_fecha_o_editor()
    local tela = tela_rotas(ROTA)
    aba(tela):call("save")
    assert_eq(tela:get("route_editor_open"), "false")
end
