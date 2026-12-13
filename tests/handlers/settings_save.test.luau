--!nonstrict
-- Settings → Web Server → Salvar (`handlers/settings/settings.save`). O
-- formulário chamava um handler que não existia: o botão não fazia nada.

local component = require("stores_de_tela").wrap(component)
local function nova()
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:eval([[
        local State = require("infra/state")
        State.enviados = 0
        State.saved_daemon_settings =
            { email = "a@b.com", registry_domain = "" }
        State.api = {
            rpc_checked = function(_self, comando)
                State.enviados += 1
                State.email_enviado = comando.SetDaemonSettings.acme_email
                    or "(nil)"
                return true, {}
            end,
            rpc = function()
                return false, "sem snapshot no teste"
            end,
        }
    ]])
    return tela
end

-- O botão Salvar do formulário do servidor web: digita o e-mail e dispara o
-- comando do ViewModel.
local function salvar(tela, email)
    tela:set("screen", "shell")
    tela:set("view", "settings")
    tela:set("settings_tab", "web")
    local vm = tela:vm("WebServerForm")
    vm:set("email", email)
    vm:set("registry_domain", "")
    vm:call("save")
end

local function enviados(tela)
    return tela:eval([[
        return tostring(require("infra/state").enviados)
    ]])
end

function test_settings_save__envia_o_que_foi_digitado()
    local tela = nova()
    salvar(tela, "  novo@b.com ")
    assert_eq(enviados(tela), "1")
    assert_eq(
        tela:eval([[ return require("infra/state").email_enviado ]]),
        "novo@b.com"
    )
end

function test_settings_save__apagar_pede_confirmacao()
    local tela = nova()
    salvar(tela, "")
    tela:answer(false)
    assert_eq(enviados(tela), "0")
    salvar(tela, "")
    tela:answer(true)
    assert_eq(enviados(tela), "1")
end

function test_settings_save__sem_leitura_inicial_nao_envia()
    local tela = nova()
    tela:eval([[ require("infra/state").saved_daemon_settings = nil ]])
    salvar(tela, "")
    assert_eq(enviados(tela), "0")
end
