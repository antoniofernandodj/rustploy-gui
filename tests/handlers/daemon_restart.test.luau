--!nonstrict
-- A atualização do daemon: a janela pergunta a cada 5 s até a versão nova
-- responder, e aí a tela muda sozinha. O `State.api` é um falso que responde
-- (ou não) conforme `State.no_ar`.

local component = require("stores_de_tela").wrap(component)

local function nova()
    local tela = component("views/app.gv", { access_key = "x" })
    tela:call("init")
    tela:eval([[
        local State = require("infra/state")
        local Stores = require("infra/screen_stores")
        State.no_ar = true
        State.versao = "0.1.113"
        State.etapa = "Installing"
        State.api = {
            rpc = function(_, comando)
                if not State.no_ar then
                    return false, "connection refused"
                end
                if comando == "DaemonStatus" then
                    return true, { DaemonStatus = { version = State.versao } }
                end
                if comando == "UpdateStatus" then
                    return true, {
                        UpdateProgress = {
                            stage = State.etapa,
                            is_helper_available = true,
                        },
                    }
                end
                return false, "fora do teste"
            end,
            rpc_checked = function()
                return false, "fora do teste"
            end,
            fetch = function()
                return nil, "fora do teste"
            end,
        }
        Stores.shell.set { daemon_version = "0.1.113" }
        Stores.updates.set {
            update_current_version = "0.1.113",
            update_latest_version = "0.1.114",
        }
        Stores.updates_shared_2.set { update_is_available = true }
        require("handlers/settings/daemon_restart").follow()
    ]])
    return tela
end

local function conferir(tela, mudanca)
    tela:eval(`local State = require("infra/state") {mudanca}`)
    tela:eval([[ require("handlers/settings/daemon_restart").poll() ]])
end

local function versao(tela)
    return tela:eval([[
        return require("infra/screen_stores").updates.update_current_version
    ]])
end

local function esperando(tela)
    return tela:eval([[
        return require("infra/state").restart_deadline > 0
    ]])
end

--- enquanto o daemon não responde, a tela diz que ele está reiniciando
function test_reiniciando()
    local tela = nova()
    assert_true(esperando(tela))
    conferir(tela, "State.no_ar = false")
    assert_eq(
        tela:eval([[
            local Stores = require("infra/screen_stores")
            return Stores.updates.update_progress_message
        ]]),
        "Restarting the daemon…"
    )
    assert_eq(versao(tela), "0.1.113")
end

--- voltou na versão nova: a tela muda sozinha, sem "Check for updates"
function test_a_versao_nova_aparece_sozinha()
    local tela = nova()
    conferir(tela, "State.no_ar = false")
    conferir(
        tela,
        'State.no_ar = true State.versao = "0.1.114" State.etapa = "Succeeded"'
    )
    assert_eq(versao(tela), "0.1.114")
    assert_eq(
        tela:eval([[
            local Stores = require("infra/screen_stores")
            return tostring(Stores.updates_shared_2.update_is_available)
        ]]),
        "false"
    )
    assert_false(esperando(tela))
    assert_eq(tela:toasts()[1].message, "Daemon updated")
end

--- falhou antes de reiniciar: para de perguntar e avisa
function test_falhou()
    local tela = nova()
    conferir(tela, 'State.etapa = "Failed"')
    assert_false(esperando(tela))
    assert_eq(versao(tela), "0.1.113")
    assert_eq(#tela:toasts(), 1)
end
