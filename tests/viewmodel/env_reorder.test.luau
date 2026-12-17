--!nonstrict
-- Arrastar uma linha: o comando da tela repassa a ordem nova a quem grava.

local component = require("stores_de_tela").wrap(component)

function test_reordenar_variaveis_do_servico_chega_ao_daemon()
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:set("screen", "shell")
    tela:set("view", "service")
    tela:set("tab", "environment")
    tela:eval([[
        require("handlers/services/services").with_spec = function(edit)
            local spec = {
                env_vars = {
                    { key = "A", value = { Plain = "1" } },
                    { key = "B", value = { Plain = "2" } },
                },
                env_comments = {},
            }
            edit(spec)
            local first, second = spec.env_vars[1], spec.env_vars[2]
            local Stores = require("infra/screen_stores")
            Stores.shell.set("daemon_version", first.key .. second.key)
        end
    ]])
    tela:render()
    tela:vm("ServiceEnvironmentTab"):call("env_reorder", '["B","A"]')
    assert_eq(
        tela:eval([[
            return require("infra/screen_stores").shell.daemon_version
        ]]),
        "BA"
    )
end
