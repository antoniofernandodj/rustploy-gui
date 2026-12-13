--!nonstrict
-- Linhas de lista das abas Domains e Data: o nome ocupa o que sobra da linha.
-- Com a largura fixa do `.env__key` (400 px) o texto à direita (porta, destino
-- do volume) ficava espremido, uma letra por linha.

local component = require("stores_de_tela").wrap(component)
local function servico(aba)
    local tela = component("views/app.gv", { access_key = "x" })
    tela:call("init")
    for k, v in
        {
            screen = "shell",
            view = "service",
            tab = aba,
            service_spec = {
                port = 80,
                domains = {
                    { domain = "app.example.com", port = 80, tls = true },
                },
            },
            service_volumes_supported = true,
            service_volume_count = 1,
            service_volume_rows = {
                {
                    source = "cache",
                    target = "/cache",
                    mode = "rw",
                    index = "1",
                },
            },
        }
    do
        tela:set(k, v)
    end
    return tela
end

local function confere(aba, texto)
    local tela = servico(aba)
    local chaves = tela:find_all({ class = "env__key--fill" })
    assert_eq(#chaves, 1)
    assert_true(
        table.find(tela:texts(), texto) ~= nil,
        "texto à direita ausente: " .. texto
    )
end

function test_aba_domains_nome_ocupa_a_sobra()
    confere("domains", "app.example.com")
end

function test_aba_dados_volume_ocupa_a_sobra()
    confere("dados", "→ /cache")
end
