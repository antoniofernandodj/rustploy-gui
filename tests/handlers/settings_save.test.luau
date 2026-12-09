--!nonstrict
-- Settings → Web Server → Salvar (`handlers/settings/settings.save`). O formulário chamava um
-- handler que não existia: o botão não fazia nada.

local function nova()
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:eval([[
        local State = require("infra/state")
        State.enviados = 0
        State.saved_daemon_settings = { email = "a@b.com", registry_domain = "" }
        State.api = {
            rpc_checked = function(_self, comando)
                State.enviados += 1
                ctx.email_enviado = comando.SetDaemonSettings.acme_email or "(nil)"
                return true, {}
            end,
            rpc = function() return false, "sem snapshot no teste" end,
        }
        function salvar(email)
            require("handlers/settings/settings").save(email, "")
        end
    ]])
    return tela
end

local function enviados(tela)
    tela:eval([[ ctx.enviados = tostring(require("infra/state").enviados) ]])
    return tela:get("enviados")
end

function test_settings_save__envia_o_que_foi_digitado()
    local tela = nova()
    tela:call("salvar", "  novo@b.com ")
    assert_eq(enviados(tela), "1")
    assert_eq(tela:get("email_enviado"), "novo@b.com")
end

function test_settings_save__apagar_pede_confirmacao()
    local tela = nova()
    tela:call("salvar", "")
    tela:answer(false)
    assert_eq(enviados(tela), "0")
    tela:call("salvar", "")
    tela:answer(true)
    assert_eq(enviados(tela), "1")
end

function test_settings_save__sem_leitura_inicial_nao_envia()
    local tela = nova()
    tela:eval([[ require("infra/state").saved_daemon_settings = nil ]])
    tela:call("salvar", "")
    assert_eq(enviados(tela), "0")
end
