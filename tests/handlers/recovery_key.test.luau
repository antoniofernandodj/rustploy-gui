--!nonstrict
-- Settings → Chave de recuperação: sem conexão os handlers são inertes, a tela
-- nasce sem chave, e "Guardei" esquece a privada da memória da tela.

-- Abre a aba `aba` das configurações e devolve o ViewModel `alias` dela.
-- campos que a sessão guarda fora dos stores (`State.session`)
local component = require("stores_de_tela").wrap(component)
local function sessao(tela, campo)
    return tela:eval(`return tostring(require("infra/state").session.{campo})`)
end

local function vm_da_aba(tela, aba, alias)
    tela:set("screen", "shell")
    tela:set("view", "settings")
    tela:set("settings_tab", aba)
    return tela:vm(alias)
end

local function nova(ctx_inicial)
    local tela = component("views/app.gv", ctx_inicial)
    tela:call("init")
    return tela
end

--- sem sessão, gerar não faz nada (nem toast, nem privada na tela)
function test_recovery_key__sem_conexao_e_inerte()
    local tela = nova({})
    vm_da_aba(tela, "recoverykey", "RecoveryFileForm"):call("generate")
    assert_eq(#tela:toasts(), 0)
    assert_eq(tela:get("recovery_key_generated"), "false")
    assert_eq(tela:get("recovery_key_private"), "")
    -- a tela nasce "sem chave": é a flag `missing` (não o inverso de
    -- `configured`) que mostra o botão de gerar
    assert_eq(tela:get("recovery_key_missing"), "true")
end

--- "Guardei em lugar seguro" apaga a privada e o conteúdo do arquivo do estado
--- da tela
function test_recovery_key__dismiss_esquece_a_privada()
    local tela = nova({
        recovery_key_generated = true,
        recovery_key_private = "AGE-SECRET-KEY-1ABC",
    })
    tela:eval(
        [[ require("infra/state").session.recovery_key_contents = "# x" ]]
    )
    vm_da_aba(tela, "recoverykey", "SettingsRecoveryKeyTab"):call(
        "recovery_key_dismiss"
    )
    tela:answer(true)
    assert_eq(tela:get("recovery_key_generated"), "false")
    assert_eq(tela:get("recovery_key_private"), "")
    assert_eq(sessao(tela, "recovery_key_contents"), "")
end

--- fechar pede confirmação: recusar mantém a chave privada na tela
function test_recovery_key__recusar_a_confirmacao_mantem_a_privada()
    local tela = nova({
        recovery_key_generated = true,
        recovery_key_private = "AGE-SECRET-KEY-1ABC",
    })
    tela:eval(
        [[ require("infra/state").session.recovery_key_contents = "# x" ]]
    )
    vm_da_aba(tela, "recoverykey", "SettingsRecoveryKeyTab"):call(
        "recovery_key_dismiss"
    )
    tela:answer(false)
    assert_eq(tela:get("recovery_key_generated"), "true")
    assert_eq(tela:get("recovery_key_private"), "AGE-SECRET-KEY-1ABC")
end

--- o formulário do arquivo de recuperação começa com o repositório, a branch e
--- a conta que o Git Sync já usa
function test_recovery_key__formulario_comeca_com_o_git_sync()
    local vm = viewmodel_test(
        "views/home/settings/recovery_file_form/recovery_file_form.vm.luau",
        {
            saved_remote = "https://github.com/org/infra.git",
            saved_branch = "estado",
            saved_provider_id = "p1",
        }
    )
    assert_eq(vm:get("remote"), "https://github.com/org/infra.git")
    assert_eq(vm:get("branch"), "estado")
    assert_eq(vm:get("provider_id"), "p1")
end

--- sem repositório, com SSH ou sem conta (para https), o que falta é dito
--- antes de ir ao daemon; remoto local dispensa a conta
function test_recovery_key__o_que_falta_para_gerar()
    local tela = nova({})
    -- Com uma API que denuncia a chamada: o que falta sai por toast antes de
    -- ir ao daemon; sem falta, o `generate` chega à API (e o toast é o dela).
    tela:eval([[
        require("infra/state").api = {
            rpc_checked = function()
                return false, "chegou-na-api"
            end,
        }
    ]])
    local vm = vm_da_aba(tela, "recoverykey", "RecoveryFileForm")
    local function falta(remote, provider_id)
        vm:set("remote", remote)
        vm:set("provider_id", provider_id)
        local antes = #tela:toasts()
        vm:call("generate")
        local toasts = tela:toasts()
        local ultimo = toasts[#toasts]
        if #toasts == antes or ultimo == nil then
            return ""
        end
        local mensagem = type(ultimo) == "table" and ultimo.message
            or tostring(ultimo)
        return if mensagem == "chegou-na-api" then "" else mensagem
    end
    assert_true(falta("", "p1"):find("infra repository", 1, true) ~= nil)
    local ssh = falta("git@github.com:o/i.git", "p1")
    assert_true(ssh:find("https", 1, true) ~= nil, ssh)
    assert_true(
        falta("https://github.com/o/i.git", ""):find("Git account", 1, true)
            ~= nil
    )
    assert_eq(falta("https://github.com/o/i.git", "p1"), "")
    assert_eq(falta("file:///srv/infra.git", ""), "")
end
