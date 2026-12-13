--!nonstrict
-- O formulário da aba Migrar (views/service/migrar/migrar.component.gv).

local component = require("stores_de_tela").wrap(component)
local function tela_migrar()
    local tela = component("views/app.gv", { access_key = "x" })
    tela:call("init")
    for k, v in
        {
            screen = "shell",
            view = "service",
            tab = "migrar",
            service_can_migrate = true,
            selected_service = "svc_1",
            migration_default_database = "app",
            migration_destinations = json.encode({
                { id = "mdb_1", name = "destino" },
            }),
        }
    do
        tela:set(k, v)
    end
    return tela
end

function test_o_banco_de_origem_comeca_preenchido()
    assert_eq(tela_migrar():vm("ServiceMigrarTab"):get("database"), "app")
end

function test_sem_destino_nao_envia()
    local tela = tela_migrar()
    tela:vm("ServiceMigrarTab"):call("start")
    assert_eq(#tela:toasts(), 1)
end

function test_trocar_de_servico_volta_ao_padrao()
    local tela = tela_migrar()
    tela:vm("ServiceMigrarTab"):set("database", "outro")
    tela:set("selected_service", "svc_2")
    assert_eq(tela:vm("ServiceMigrarTab"):get("database"), "app")
end
