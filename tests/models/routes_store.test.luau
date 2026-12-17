--!nonstrict
-- O Model das rotas próprias (views/scripts/domain/routes_store.luau): do
-- `Route` do protocolo ao formulário do editor e de volta, e a conversa com a
-- API.

local Store = require("domain/routes_store")
local Client = require("infra/net/api")

local function fake(responses)
    local sent = {}
    return {
        sent = sent,
        -- o `fetch` de verdade: ele chama o `rpc_checked` deste falso
        fetch = Client.fetch,
        rpc_checked = function(_, command)
            table.insert(sent, command)
            if responses == false then
                return false, "recusado"
            end
            return true, responses or {}
        end,
    }
end

local snap = {
    projects = { { id = "p1", name = "loja" } },
    services = {
        {
            project_name = "loja",
            service = {
                id = "s1",
                spec = { name = "web", project_id = "p1" },
            },
        },
    },
}

local forward = {
    id = "r1",
    project_id = "p1",
    domain = "loja.example.com",
    tls = true,
    action = {
        Forward = {
            rules = {
                {
                    path_prefix = "/api",
                    service_id = "s1",
                    port = 8080,
                    strip_prefix = true,
                },
            },
        },
    },
    basic_auth = { user = "ana" },
}

function test_load_guarda_por_id_e_descreve_o_alvo()
    local api = fake { Routes = { forward } }
    local rows = Store.load(api, snap)
    assert_eq(#rows, 1)
    assert_eq(rows[1].domain, "loja.example.com")
    -- o sufixo "(sem prefixo)" passa pelo i18n; o começo não
    assert_eq(
        string.sub(rows[1].target, 1, #"/api → web:8080"),
        "/api → web:8080"
    )
    assert_eq(Store.route("r1").domain, "loja.example.com")
end

function test_nova_rota_comeca_no_primeiro_projeto_com_uma_linha()
    local form = Store.open_form(snap, nil)
    assert_eq(form.route_id, "")
    assert_eq(form.owner_project, "p1")
    assert_eq(form.editor_mode, "forward")
    assert_eq(Store.rule_at("1").path_prefix, "/")
    assert_nil(Store.rule_at("2"))
end

function test_editar_e_gravar_devolve_a_mesma_rota()
    local form = Store.open_form(snap, forward)
    assert_eq(form.auth_on, true)
    assert_eq(form.auth_user, "ana")
    assert_eq(Store.rule_at("1").port, "8080")
    Store.set_rule("1", "port", "9090")
    Store.set_rule("1", "strip_prefix", false)
    local route = Store.build_route(form)
    assert_eq(route.id, "r1")
    assert_eq(route.tls, true)
    local rule = route.action.Forward.rules[1]
    assert_eq(rule.port, 9090)
    assert_eq(rule.strip_prefix, false)
    -- senha vazia numa edição = manter a gravada (o campo some do JSON)
    assert_eq(route.basic_auth.user, "ana")
    assert_nil(route.basic_auth.password)
end

function test_redirecionamento()
    local form = Store.open_form(snap, nil)
    form.editor_mode = "redirect"
    form.redirect_to = " https://outra.example.com "
    form.permanent = false
    local route = Store.build_route(form)
    assert_eq(route.action.Redirect.to, "https://outra.example.com")
    assert_eq(route.action.Redirect.permanent, false)
    assert_nil(route.action.Forward)
end

function test_save_e_delete_devolvem_o_erro()
    local api = fake()
    assert_nil(Store.save(api, forward))
    assert_eq(api.sent[1].RouteSave.route.id, "r1")
    assert_nil(Store.delete(api, "r1"))
    assert_eq(api.sent[2].RouteDelete.route_id, "r1")
    assert_eq(Store.delete(fake(false), "r1"), "recusado")
end
