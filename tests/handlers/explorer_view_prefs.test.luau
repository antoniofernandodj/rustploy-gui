--!nonstrict
-- O Explorador lembra, neste computador, a vista de cada pasta (por servidor)
-- e as barras de ferramentas e de status e a largura da árvore — fechar e
-- abrir o app não pode voltar tudo ao padrão.
--
-- Cada teste começa com o `storage` vazio (glacier-ui 0.191).

local component = require("stores_de_tela").wrap(component)

local LOJA = "projects/p:p_loja"
local BLOG = "projects/p:p_blog"
local SERVIDOR = "https://prefs.test:9797"

-- Uma "abertura do app": instância nova, módulos novos, mesmo `storage`.
local function abre()
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:set("screen", "shell")
    tela:set("view", "explorer")
    tela:eval(string.format(
        [[
            local State = require("infra/state")
            require("infra/screen_stores").api.set { api_url = %q }
            State.snap = {
                projects = {
                    { id = "p_loja", name = "loja" },
                    { id = "p_blog", name = "blog" },
                },
                services = {},
                jobs = {},
            }
            State.api = nil
            require("handlers/shell/explorer").enter()
        ]],
        SERVIDOR
    ))
    return tela
end

local function vai(tela, caminho)
    tela:eval(string.format(
        [[ require("handlers/shell/explorer").navigate(%q) ]],
        caminho
    ))
end

local function vista(tela)
    return tela:eval([[
        return require("infra/screen_stores").explorer.explorer_mode
    ]])
end

--- cada pasta guarda a sua vista, e ela volta ao reabrir o app
function test_vista_por_pasta_sobrevive_a_reabrir()
    local tela = abre()
    vai(tela, LOJA)
    tela:eval([[ require("handlers/shell/explorer").set_mode("details") ]])
    vai(tela, BLOG)
    tela:eval([[ require("handlers/shell/explorer").set_mode("large") ]])
    vai(tela, LOJA)
    assert_eq(vista(tela), "details", "voltar à pasta traz a vista dela")

    local de_novo = abre()
    vai(de_novo, LOJA)
    assert_eq(vista(de_novo), "details")
    vai(de_novo, BLOG)
    assert_eq(vista(de_novo), "large")
end

--- a pasta sem vista escolhida abre na última escolhida em qualquer pasta
function test_pasta_nova_usa_a_ultima_vista()
    local tela = abre()
    assert_eq(vista(tela), "icons", "sem nada guardado, ícones")
    vai(tela, LOJA)
    tela:eval([[ require("handlers/shell/explorer").set_mode("details") ]])
    vai(tela, BLOG)
    assert_eq(vista(tela), "details")
end

--- barra de ferramentas, de status e largura da árvore voltam ao reabrir
function test_barras_e_largura_sobrevivem_a_reabrir()
    local tela = abre()
    tela:eval([[
        local E = require("handlers/shell/explorer")
        E.toggle_toolbar()
        E.toggle_status()
        local Stores = require("infra/screen_stores")
        Stores.explorer.set { explorer_sizes = "420 fill" }
        E.publish()
    ]])

    local de_novo = abre()
    local estado = de_novo:eval([[
        local e = require("infra/screen_stores").explorer
        return tostring(e.explorer_show_toolbar) .. ","
            .. tostring(e.explorer_show_status) .. "," .. e.explorer_sizes
    ]])
    assert_eq(estado, "false,false,420 fill")
end
