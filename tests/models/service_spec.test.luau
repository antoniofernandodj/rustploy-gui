--!nonstrict
-- domain/service_spec.luau: o que muda no spec ao mexer em domínios e portas.

local ServiceSpec = require("domain/service_spec")

-- API falsa: guarda o que o ServiceUpdate recebeu.
local function api_falsa(spec, aceita)
    local api = { enviado = nil }
    function api:rpc(_)
        if spec == nil then
            return false, "fora do ar"
        end
        return true, { Service = { spec = spec } }
    end
    function api:rpc_checked(command)
        self.enviado = command.ServiceUpdate
        if aceita == false then
            return false, "recusado"
        end
        return true, {}
    end
    return api
end

function test_dominio_novo_e_repetido()
    local spec = { domains = json.array({}) }
    ServiceSpec.put_domain(spec, { domain = "a.br", port = 80, tls = true })
    ServiceSpec.put_domain(spec, { domain = "b.br", tls = false })
    ServiceSpec.put_domain(spec, { domain = "a.br", port = 81, tls = false })
    assert_eq(#spec.domains, 2)
    assert_eq(spec.domains[1].port, 81)
    assert_false(spec.domains[1].tls)
end

function test_dominio_legado_vira_lista()
    local spec = { domain = "velho.br", tls_enabled = true }
    ServiceSpec.put_domain(spec, { domain = "novo.br", tls = false })
    assert_eq(#spec.domains, 2)
    assert_eq(spec.domains[1].domain, "velho.br")
    assert_true(spec.domains[1].tls)
    assert_nil(spec.domain)
    assert_false(spec.tls_enabled)
end

function test_remover_dominio()
    local spec = { domain = "velho.br" }
    ServiceSpec.remove_domain(spec, "velho.br")
    assert_eq(#spec.domains, 0)
end

function test_formulario_de_dominio()
    local vazio, problema = ServiceSpec.domain_route("   ", "", false)
    assert_nil(vazio)
    assert_not_nil(problema)
    local rota = ServiceSpec.domain_route(" a.br ", " 8080 ", true)
    assert_eq(rota.domain, "a.br")
    assert_eq(rota.port, 8080)
    assert_true(rota.tls)
    assert_nil(ServiceSpec.domain_route("a.br", "", false).port)
end

function test_portas_validas_e_invalidas()
    assert_eq(ServiceSpec.parse_port(" 80 "), 80)
    assert_eq(ServiceSpec.parse_port("65535"), 65535)
    for _, texto in { "", "0", "65536", "1.5", "abc", "-1" } do
        assert_nil(ServiceSpec.parse_port(texto))
    end
end

function test_formulario_de_porta_tcp()
    local rota = ServiceSpec.tcp_route("", "", "", false)
    assert_eq(rota.host_port, 0)
    assert_nil(rota.container_port)
    assert_nil(rota.label)
    local cheia = ServiceSpec.tcp_route("20000", "9001", " console ", true)
    assert_eq(cheia.host_port, 20000)
    assert_eq(cheia.container_port, 9001)
    assert_eq(cheia.label, "console")
    assert_true(cheia.tls)
    local _, host = ServiceSpec.tcp_route("0", "", "", false)
    local _, container = ServiceSpec.tcp_route("", "x", "", false)
    assert_not_nil(host)
    assert_not_nil(container)
    assert_true(host ~= container)
end

function test_porta_tcp_manual_edita_e_automatica_acrescenta()
    local spec = { host_port = 20000 }
    ServiceSpec.put_tcp_port(spec, { host_port = 20000, tls = true })
    assert_eq(#spec.tcp_ports, 1)
    assert_true(spec.tcp_ports[1].tls)
    ServiceSpec.put_tcp_port(spec, { host_port = 0, tls = false })
    ServiceSpec.put_tcp_port(spec, { host_port = 0, tls = false })
    assert_eq(#spec.tcp_ports, 3)
    assert_eq(spec.host_port, 20000)
end

function test_https_e_remocao_de_porta()
    local spec = { tcp_ports = { { host_port = 1 }, { host_port = 2 } } }
    ServiceSpec.set_tcp_port_tls(spec, 2, true)
    assert_true(spec.tcp_ports[2].tls)
    assert_nil(spec.tcp_ports[1].tls)
    ServiceSpec.remove_tcp_port(spec, 1)
    assert_eq(#spec.tcp_ports, 1)
    assert_eq(spec.tcp_ports[1].host_port, 2)
end

function test_update_envia_o_spec_inteiro()
    local api = api_falsa({ name = "api", port = 80 })
    local ok = ServiceSpec.update(api, "svc_1", function(spec)
        spec.port = 81
    end)
    assert_true(ok)
    assert_eq(api.enviado.id, "svc_1")
    assert_eq(api.enviado.spec.name, "api")
    assert_eq(api.enviado.spec.port, 81)
end

function test_update_diz_onde_falhou()
    local ok, _, ao_carregar = ServiceSpec.update(
        api_falsa(nil),
        "svc_1",
        function() end
    )
    assert_false(ok)
    assert_true(ao_carregar)
    local recusado, mensagem, carga = ServiceSpec.update(
        api_falsa({}, false),
        "svc_1",
        function() end
    )
    assert_false(recusado)
    assert_eq(mensagem, "recusado")
    assert_false(carga)
end
