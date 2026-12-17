--!nonstrict
-- "Parar tudo" (handlers/services/stop_all.luau).

local component = require("stores_de_tela").wrap(component)

local function nova(rodando)
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:eval(string.format([[
        local State = require("infra/state")
        State.parou = 0
        State.snap = { status = { services_running = %d } }
        State.api = {
            fetch = require("infra/net/api").fetch,
            rpc_checked = function(_self, comando)
                if comando == "StopAllManaged" then
                    State.parou += 1
                    return true, { StopAllResult = { count = 2 } }
                end
                return true, {}
            end,
            rpc = function() return false, "sem daemon no teste" end,
        }
        require("handlers/services/stop_all").run()
    ]], rodando))
    return tela
end

local function pedidos(tela)
    return tela:eval([[ return require("infra/state").parou ]])
end

--- confirmado, para tudo
function test_parar_tudo__confirmado()
    local tela = nova(2)
    tela:answer(true)
    assert_eq(pedidos(tela), 1)
end

--- cancelado, não para nada
function test_parar_tudo__cancelado()
    local tela = nova(2)
    tela:answer(false)
    assert_eq(pedidos(tela), 0)
end

--- sem serviço rodando, nem pergunta
function test_parar_tudo__nada_rodando()
    assert_eq(pedidos(nova(0)), 0)
end
