--!nonstrict
-- O formulário "montar volume" da aba Data
-- (views/service/volume_attach.vm.luau).

local component = require("stores_de_tela").wrap(component)
local function tela_volume()
    local tela = component("views/app.gv", { access_key = "x" })
    tela:call("init")
    for k, v in
        {
            screen = "shell",
            view = "service",
            tab = "dados",
            service_volumes_supported = true,
            selected_service = "svc_1",
            service_volume_options = json.encode({
                { name = "vol_a", label = "vol_a", orphan = false },
            }),
        }
    do
        tela:set(k, v)
    end
    tela:eval([[
        local State = require("infra/state")
        local Services = require("handlers/services/services")
        Services.fetch_service_detail = function() end
        State.enviados = {}
        State.recusa = false
        State.api = {
            rpc_checked = function(_, command)
                if State.recusa then
                    return false, "recusado"
                end
                table.insert(
                    State.enviados,
                    json.encode(command.ServiceVolumeAttach)
                )
                return true, {}
            end,
        }
    ]])
    return tela
end

local function aba(tela)
    return tela:vm("VolumeAttachForm")
end

local function enviados(tela)
    return json.decode(tela:eval([[
        return json.encode(require("infra/state").enviados)
    ]]))
end

function test_sem_destino_ou_origem_nao_envia()
    local tela = tela_volume()
    local vm = aba(tela)
    vm:call("attach")
    vm:set("existing", "vol_a")
    vm:call("attach")
    assert_eq(#enviados(tela), 0)
    assert_eq(#tela:toasts(), 2)
end

function test_o_nome_digitado_vence_o_volume_escolhido()
    local tela = tela_volume()
    local vm = aba(tela)
    vm:set("existing", "vol_a")
    vm:set("name", " novo ")
    vm:set("target", "/data")
    vm:set("read_only", true)
    vm:call("attach")
    local volume = json.decode(enviados(tela)[1]).volume
    assert_eq(volume.host_path, "novo")
    assert_eq(volume.container_path, "/data")
    assert_eq(volume.read_only, true)
    assert_eq(json.decode(enviados(tela)[1]).service_id, "svc_1")
    assert_eq(vm:get("name"), "")
    assert_eq(vm:get("read_only"), false)
end

function test_recusa_mantem_o_formulario()
    local tela = tela_volume()
    tela:eval([[ require("infra/state").recusa = true ]])
    local vm = aba(tela)
    vm:set("existing", "vol_a")
    vm:set("target", "/data")
    vm:call("attach")
    assert_eq(vm:get("target"), "/data")
end

function test_trocar_de_servico_limpa()
    local tela = tela_volume()
    aba(tela):set("target", "/x")
    tela:set("selected_service", "svc_2")
    assert_eq(aba(tela):get("target"), "")
end
