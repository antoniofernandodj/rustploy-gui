--!nonstrict
-- A aba Domains pelo ViewModel (views/service/domains/domains.vm.luau): o que
-- se digita é da aba, os comandos falam com a API e as remoções confirmam
-- antes. O `State.api` é um falso injetado na VM da tela.

local component = require("stores_de_tela").wrap(component)
local function tela_domains()
    local tela = component("views/app.gv", { access_key = "x" })
    tela:call("init")
    for k, v in
        {
            screen = "shell",
            view = "service",
            tab = "domains",
            selected_service = "svc_1",
            service_spec = {
                port = 80,
                domains = { { domain = "a.br", port = 80 } },
                tcp_ports = {
                    { host_port = 20000, container_port = 80, tls = true },
                },
            },
            service_port_suggestions = {
                { port = "9001", label = "console", text = "9001 console" },
            },
            service_port_suggestions_count = 1,
        }
    do
        tela:set(k, v)
    end
    tela:eval([[
        local State = require("infra/state")
        -- o refetch do detalhe, depois de salvar, não é assunto desta aba
        local Services = require("handlers/services/services")
        Services.fetch_service_detail = function() end
        State.enviados = {}
        State.recusa = false
        State.api = {
            rpc = function(_, command)
                if type(command) == "table" and command.ServiceGet then
                    return true,
                        {
                            Service = {
                                spec = {
                                    domains = json.array({
                                        { domain = "a.br", tls = false },
                                    }),
                                    tcp_ports = json.array({
                                        { host_port = 20000, tls = true },
                                    }),
                                },
                            },
                        }
                end
                return false, "fora do teste"
            end,
            rpc_checked = function(_, command)
                if State.recusa then
                    return false, "recusado"
                end
                table.insert(
                    State.enviados,
                    json.encode(command.ServiceUpdate.spec)
                )
                return true, {}
            end,
        }
    ]])
    return tela
end

local function enviados(tela)
    return tonumber(tela:eval([[
        return #require("infra/state").enviados
    ]]))
end

local function ultimo(tela)
    return tela:eval([[
        local e = require("infra/state").enviados
        return e[#e] or ""
    ]])
end

local function aba(tela)
    return tela:vm("ServiceDomainsTab")
end

function test_dominio_vazio_mostra_o_erro_e_nao_envia()
    local tela = tela_domains()
    local vm = aba(tela)
    assert_eq(vm:errors(), {})
    vm:call("add_domain")
    assert_not_nil(vm:errors().domain)
    assert_nil(vm:errors().tcp_host_port)
    assert_has_text(tela, vm:errors().domain)
    assert_eq(enviados(tela), 0)
end

function test_dominio_adicionado_limpa_o_formulario_sem_erro()
    local tela = tela_domains()
    local vm = aba(tela)
    vm:set("domain", "b.br")
    vm:set("port", "8080")
    vm:set("tls", true)
    vm:call("add_domain")
    assert_eq(enviados(tela), 1)
    assert_true(string.find(ultimo(tela), "b.br", 1, true) ~= nil)
    assert_eq(vm:get("domain"), "")
    assert_eq(vm:get("tls"), false)
    assert_eq(vm:errors(), {})
end

function test_recusa_do_daemon_mantem_o_que_foi_digitado()
    local tela = tela_domains()
    tela:eval([[ require("infra/state").recusa = true ]])
    local vm = aba(tela)
    vm:set("domain", "b.br")
    vm:call("add_domain")
    assert_eq(vm:get("domain"), "b.br")
end

-- O widget ligado ao campo `name` do ViewModel.
local function campo(tela, kind, name)
    for _, node in tela:find_all({ kind = kind }) do
        local chave = node.attrs.value_var or node.attrs.checked_var or ""
        if string.match(chave, "^__estado%..+%." .. name .. "$") then
            return chave
        end
    end
    local vistos = {}
    for _, node in tela:find_all({ kind = kind }) do
        table.insert(vistos, json.encode(node.attrs))
    end
    fail(`sem {kind} ligado a {name}: {table.concat(vistos, " | ")}`)
    return ""
end

function test_digitar_e_marcar_pelos_widgets()
    local tela = tela_domains()
    tela:input(campo(tela, "textinput", "domain"), "c.br")
    assert_eq(aba(tela):get("domain"), "c.br")
    tela:input(campo(tela, "toggle", "tls"), "true", "bool")
    assert_eq(aba(tela):get("tls"), true)
end

function test_porta_tcp_invalida_marca_o_campo_certo()
    local tela = tela_domains()
    local vm = aba(tela)
    vm:set("tcp_container_port", "70000")
    vm:call("add_tcp_port")
    assert_not_nil(vm:errors().tcp_container_port)
    assert_nil(vm:errors().tcp_host_port)
    assert_nil(vm:errors().domain)
    assert_eq(enviados(tela), 0)
    vm:set("tcp_container_port", "9001")
    vm:call("add_tcp_port")
    assert_eq(enviados(tela), 1)
    assert_eq(vm:get("tcp_container_port"), "")
end

function test_remover_confirma_antes()
    local tela = tela_domains()
    local vm = aba(tela)
    for _, comando in
        { { "remove_domain", "a.br" }, { "remove_tcp_port", "20000" } }
    do
        local antes = enviados(tela)
        vm:call(comando[1], comando[2])
        vm:answer(false)
        assert_eq(enviados(tela), antes)
        vm:call(comando[1], comando[2])
        vm:answer(true)
        assert_eq(enviados(tela), antes + 1)
    end
end

function test_https_da_porta_parte_do_que_a_linha_mostra()
    local tela = tela_domains()
    local vm = aba(tela)
    vm:call("toggle_tcp_tls", "20000")
    vm:answer(true)
    assert_true(string.find(ultimo(tela), '"tls":false', 1, true) ~= nil)
end

function test_sugestao_preenche_porta_e_rotulo()
    local tela = tela_domains()
    local vm = aba(tela)
    vm:call("pick_port", "9001")
    assert_eq(vm:get("tcp_container_port"), "9001")
    assert_eq(vm:get("tcp_label"), "console")
end

function test_trocar_de_aba_preserva_e_trocar_de_servico_limpa()
    local tela = tela_domains()
    aba(tela):set("domain", "digitando")
    tela:set("tab", "general")
    tela:render()
    tela:set("tab", "domains")
    tela:render()
    assert_eq(aba(tela):get("domain"), "digitando")
    tela:set("selected_service", "svc_2")
    tela:render()
    assert_eq(aba(tela):get("domain"), "")
end

function test_trocar_de_servico_com_a_aba_fechada_tambem_limpa()
    local tela = tela_domains()
    aba(tela):set("domain", "digitando")
    tela:set("tab", "general")
    tela:render()
    tela:set("selected_service", "svc_2")
    tela:set("tab", "domains")
    tela:render()
    assert_eq(aba(tela):get("domain"), "")
end
