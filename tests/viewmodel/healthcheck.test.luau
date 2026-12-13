--!nonstrict
-- A aba Healthcheck pelo ViewModel (views/service/healthcheck.vm.luau): os
-- campos nascem do healthcheck gravado e o que se edita só vai para o spec ao
-- salvar.

local component = require("stores_de_tela").wrap(component)
local function tela_hc()
    local tela = component("views/app.gv", { access_key = "x" })
    tela:call("init")
    for k, v in
        {
            screen = "shell",
            view = "service",
            tab = "healthcheck",
            selected_service = "svc_1",
            service_spec = {
                healthcheck = {
                    kind = { Http = { path = "/up", expected_status = 204 } },
                    interval_secs = 10,
                    timeout_secs = 3,
                    retries = 2,
                    start_period_secs = 5,
                },
            },
        }
    do
        tela:set(k, v)
    end
    tela:eval([[
        local State = require("infra/state")
        local Services = require("handlers/services/services")
        Services.fetch_service_detail = function() end
        State.enviados = {}
        State.api = {
            rpc = function(_, command)
                if type(command) == "table" and command.ServiceGet then
                    return true,
                        {
                            Service = {
                                spec = {
                                    healthcheck = {
                                        kind = "Tcp",
                                        interval_secs = 30,
                                        timeout_secs = 5,
                                        retries = 3,
                                        start_period_secs = 0,
                                    },
                                },
                            },
                        }
                end
                return false, "fora do teste"
            end,
            rpc_checked = function(_, command)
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

local function aba(tela)
    return tela:vm("ServiceHealthcheckTab")
end

local function ultimo(tela)
    return json.decode(tela:eval([[
        local e = require("infra/state").enviados
        return e[#e] or ""
    ]]))
end

function test_os_campos_nascem_do_healthcheck_gravado()
    local vm = aba(tela_hc())
    assert_eq(vm:get("kind"), "http")
    assert_eq(vm:get("path"), "/up")
    assert_eq(vm:get("status"), "204")
    assert_eq(vm:get("interval"), "10")
end

function test_salvar_envia_o_que_foi_editado()
    local tela = tela_hc()
    local vm = aba(tela)
    vm:set("path", "/health")
    vm:set("retries", "7")
    vm:call("save")
    local hc = ultimo(tela).healthcheck
    assert_eq(hc.kind.Http.path, "/health")
    assert_eq(hc.kind.Http.expected_status, 204)
    assert_eq(hc.retries, 7)
    assert_eq(hc.interval_secs, 10)
end

function test_numero_ilegivel_mantem_o_gravado()
    local tela = tela_hc()
    local vm = aba(tela)
    vm:set("kind", "tcp")
    vm:set("interval", "abc")
    vm:call("save")
    local hc = ultimo(tela).healthcheck
    assert_eq(hc.kind, "Tcp")
    assert_eq(hc.interval_secs, 30)
end

function test_trocar_de_servico_volta_ao_gravado()
    local tela = tela_hc()
    local vm = aba(tela)
    vm:set("path", "/lixo")
    tela:set("selected_service", "svc_2")
    assert_eq(aba(tela):get("path"), "/up")
end
