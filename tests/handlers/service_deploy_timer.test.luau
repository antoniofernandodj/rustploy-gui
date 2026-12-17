--!nonstrict
-- O cronômetro de deploy na tela do serviço vale para qualquer deploy dele,
-- também o que outra pessoa (ou um webhook) disparou.

local component = require("stores_de_tela").wrap(component)

local function com_deploy_em(servico)
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:eval(string.format(
        [[
            local Stores = require("infra/screen_stores")
            Stores.selection_service.set { selected_service = "s_api" }
            require("handlers/shell/stream").publish_deploy_timer {
                {
                    deployment_id = "d1",
                    service_id = %q,
                    elapsed_secs = 65,
                },
            }
        ]],
        servico
    ))
    return tela
end

local function campo(tela, nome)
    return tela:eval("return require('infra/screen_stores').service." .. nome)
end

--- um deploy deste serviço, não pedido daqui, mostra o tempo
function test_cronometro__deploy_de_fora()
    local tela = com_deploy_em("s_api")
    assert_eq(campo(tela, "service_deploy_running"), true)
    assert(string.find(campo(tela, "service_deploy_elapsed"), "5", 1, true))
end

--- o deploy de outro serviço não aparece nesta tela
function test_cronometro__deploy_de_outro_servico()
    local tela = com_deploy_em("s_outro")
    assert_eq(campo(tela, "service_deploy_running"), false)
end
