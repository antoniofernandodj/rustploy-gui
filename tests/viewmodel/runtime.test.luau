--!nonstrict
-- O formulário de execução da aba Avançado (views/service/runtime.vm.luau):
-- réplicas, comando, autostart e auto-deploy partem do spec gravado e só vão
-- para o serviço ao salvar.

local component = require("stores_de_tela").wrap(component)
local function tela_runtime()
    local tela = component("views/app.gv", { access_key = "x" })
    tela:call("init")
    for k, v in
        {
            screen = "shell",
            view = "service",
            tab = "advanced",
            selected_service = "svc_1",
            service_source_kind = "Registry",
            service_spec = {
                replicas = 2,
                run_command = "serve",
                autostart = false,
                registry_auto_deploy = true,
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
                                    replicas = 2,
                                    run_command = "serve",
                                    autostart = false,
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
    return tela:vm("AdvancedRuntimeForm")
end

local function ultimo(tela)
    return json.decode(tela:eval([[
        local e = require("infra/state").enviados
        return e[#e] or ""
    ]]))
end

function test_os_campos_nascem_do_spec_gravado()
    local vm = aba(tela_runtime())
    assert_eq(vm:get("replicas"), "2")
    assert_eq(vm:get("run_command"), "serve")
    assert_eq(vm:get("autostart"), false)
    assert_eq(vm:get("registry_auto_deploy"), true)
end

function test_salvar_envia_o_editado()
    local tela = tela_runtime()
    local vm = aba(tela)
    vm:set("replicas", "4")
    vm:set("run_command", "  ")
    vm:set("autostart", true)
    vm:call("save")
    local spec = ultimo(tela)
    assert_eq(spec.replicas, 4)
    assert_nil(spec.run_command)
    assert_eq(spec.autostart, true)
end

function test_replicas_invalida_vira_um()
    local tela = tela_runtime()
    local vm = aba(tela)
    vm:set("replicas", "0")
    vm:call("save")
    assert_eq(ultimo(tela).replicas, 1)
end

function test_trocar_de_servico_volta_ao_gravado()
    local tela = tela_runtime()
    aba(tela):set("replicas", "9")
    tela:set("selected_service", "svc_2")
    assert_eq(aba(tela):get("replicas"), "2")
end
