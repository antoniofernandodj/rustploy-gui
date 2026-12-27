--!nonstrict
-- Settings → Web Server → "Claude no celular e na web": a URL vem do daemon
-- (`mcp_https_url`) e o token copiado é o da API, não o de conexão.

local component = require("stores_de_tela").wrap(component)

local function nova(url)
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:eval(string.format(
        [[
        local State = require("infra/state")
        State.api = {
            token = "token-da-api",
            base_url = "https://rp.exemplo.com:9797",
            rpc = function(_self, comando)
                if comando == "GetDaemonSettings" then
                    return true, { DaemonSettings = {
                        public_base_url = "https://rp.exemplo.com:9797",
                        mcp_https_url = %s,
                    } }
                end
                return false, "fora do teste"
            end,
            rpc_checked = function()
                return false, "fora do teste"
            end,
        }
        require("handlers/settings/server_settings").load()
    ]],
        url
    ))
    return tela
end

function test_settings_claude_connector__mostra_a_url_do_daemon()
    local tela = nova('"https://rp.exemplo.com/mcp"')
    assert_eq(tela:get("server_mcp_https_url"), "https://rp.exemplo.com/mcp")
end

--- Daemon antigo (sem o campo) ou MCP não publicado: fica vazio e a tela
--- explica o que falta.
function test_settings_claude_connector__sem_publicacao_fica_vazio()
    local tela = nova("nil")
    assert_eq(tela:get("server_mcp_https_url"), "")
end
