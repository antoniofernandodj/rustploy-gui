--!nonstrict
-- Settings → Backups pelo ViewModel
-- (views/home/settings/backups/backups.vm.luau): o formulário nasce com
-- padrões seguros, lê o destino gravado, nunca guarda a chave secreta que
-- volta do daemon e confirma antes de remover.

local component = require("stores_de_tela").wrap(component)
local function tela_backups(com_api)
    local tela = component("views/app.gv", { access_key = "x" })
    tela:call("init")
    tela:eval([[
        local State = require("infra/state")
        State.enviados = {}
        State.recusa = false
        State.confirmacoes = 0
        State.api = ]] .. (com_api and [[{
            rpc_checked = function(_, command)
                if command == "BackupDestinationGet" then
                    return true, { BackupDestination = {
                        configured = true, secret_set = true,
                        recovery_configured = true,
                        endpoint = "https://s3.example.com", region = "eu-1",
                        bucket = "b", prefix = "p", path_style = false,
                        access_key = "AK",
                    } }
                end
                if State.recusa then return false, "recusado" end
                if command == "BackupDestinationClear" then
                    table.insert(State.enviados, "clear")
                    return true, {}
                end
                local nome = next(command)
                local destination = command[nome].destination
                table.insert(State.enviados, json.encode(destination))
                return true, { BackupDestination = {
                    configured = true,
                    secret_set = true,
                    recovery_configured = true,
                    endpoint = destination.endpoint,
                } }
            end,
        }]] or "nil"))
    for k, v in
        { screen = "shell", view = "settings", settings_tab = "backups" }
    do
        tela:set(k, v)
    end
    return tela
end

local function aba(tela)
    return tela:vm("SettingsBackupsTab")
end

local function enviados(tela)
    return json.decode(tela:eval([[
        return json.encode(require("infra/state").enviados)
    ]]))
end

function test_o_formulario_nasce_com_padroes_seguros_sem_conexao()
    local vm = aba(tela_backups(false))
    assert_eq(vm:get("region"), "us-east-1")
    assert_eq(vm:get("path_style"), true)
    assert_eq(vm:get("configured"), false)
    assert_eq(vm:get("secret_key"), "")
end

function test_sem_conexao_salvar_testar_e_remover_sao_inertes()
    local tela = tela_backups(false)
    local vm = aba(tela)
    vm:call("save")
    vm:call("test_connection")
    vm:call("clear")
    assert_eq(#tela:toasts(), 0)
    assert_eq(vm:get("message"), "")
end

function test_abrir_a_aba_le_o_destino_gravado()
    local vm = aba(tela_backups(true))
    assert_eq(vm:get("endpoint"), "https://s3.example.com")
    assert_eq(vm:get("region"), "eu-1")
    assert_eq(vm:get("path_style"), false)
    assert_eq(vm:get("secret_set"), true)
    assert_eq(vm:get("secret_key"), "")
    assert_eq(vm:get("recovery_missing"), false)
end

function test_salvar_envia_o_digitado_e_apaga_a_chave_do_campo()
    local tela = tela_backups(true)
    local vm = aba(tela)
    vm:set("bucket", "  novo  ")
    vm:set("secret_key", "segredo")
    vm:call("save")
    local enviado = enviados(tela)[1]
    assert_true(string.find(enviado, '"bucket":"novo"', 1, true) ~= nil)
    assert_true(string.find(enviado, '"secret_key":"segredo"', 1, true) ~= nil)
    assert_eq(vm:get("secret_key"), "")
end

function test_chave_vazia_nao_vai_no_pedido()
    local tela = tela_backups(true)
    aba(tela):call("save")
    assert_true(string.find(enviados(tela)[1], "secret_key", 1, true) == nil)
end

function test_remover_pede_confirmacao_e_limpa()
    local tela = tela_backups(true)
    local vm = aba(tela)
    vm:call("clear")
    vm:answer(false)
    assert_eq(#enviados(tela), 0)
    assert_eq(vm:get("configured"), true)
    vm:call("clear")
    vm:answer(true)
    assert_eq(enviados(tela)[1], "clear")
    assert_eq(vm:get("configured"), false)
end
