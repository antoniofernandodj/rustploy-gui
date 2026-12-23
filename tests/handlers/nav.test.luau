--!nonstrict
-- A visão de cada janela, as abas e o "voltar" (handlers/shell/nav.luau), sem
-- conexão.

local component = require("stores_de_tela").wrap(component)
local function nova()
    local tela = component("views/app.gv")
    tela:call("init")
    tela:set("screen", "shell")
    return tela
end

local function abre(tela, visao)
    tela:eval(
        string.format("require('handlers/shell/nav').open_view(%q)", visao)
    )
end

--- cada mini-app mostra a própria visão
function test_visoes__cada_mini_app_mostra_a_sua()
    for _, visao in { "deployments", "running", "runtime", "support" } do
        local tela = nova()
        abre(tela, visao)
        assert_eq(tela:get("view"), visao)
    end
end

--- o Deploy Engine e o Ingress abrem na primeira aba; as Configurações, sem
--- seção nenhuma, até a pessoa escolher
function test_visoes__abrem_na_primeira_aba()
    local tela = nova()
    abre(tela, "deploy_engine")
    assert_eq(tela:get("deploy_engine_tab"), "fila")
    abre(tela, "ingress")
    assert_eq(tela:get("ingress_tab"), "domains")
    tela:vm("HomeIngress"):call("ingress_tab", "custom")
    assert_eq(tela:get("ingress_tab"), "custom")
    abre(tela, "settings")
    assert_eq(tela:get("settings_tab"), "")
end

--- cada aba grava a sua chave
function test_abas_e_campos__cada_aba_grava_a_sua_chave()
    local tela = nova()
    tela:set("view", "deploy_engine")
    tela:vm("HomeDeployEngine"):call("deploy_engine_tab", "historico")
    tela:set("view", "service")
    tela:vm("ServiceDetail"):call("tab", "domains")
    assert_eq(tela:get("tab"), "domains")
    tela:set("tab", "general")
    tela:vm("ServiceGeneralTab"):call("select_provider_tab", "github")
    assert_eq(tela:get("deploy_engine_tab"), "historico")
    assert_eq(tela:get("provider_tab"), "github")
end

--- fora do Explorador, voltar não muda nada (o histórico é das abas dele)
function test_voltar__fora_do_explorador_nao_faz_nada()
    local tela = nova()
    abre(tela, "runtime")
    tela:call("on_back")
    assert_eq(tela:get("view"), "runtime")
end

--- o aviso de fechamento de um mini-app tira só a pill dele da barra de
--- tarefas
function test_mini_apps__a_janela_fechada_sai_da_barra()
    local tela = nova()
    local pills = tela:eval([[
        local Stores = require("infra/screen_stores")
        Stores.desktop.set(
            "desktop_windows",
            { { id = "infra#1" }, { id = "running#2" } }
        )
        local Broadcasts = require("handlers/shell/broadcasts")
        Broadcasts.handle("mini_app_closed", { id = "infra#1" })
        local ids = {}
        for _, window in ipairs(Stores.desktop.desktop_windows) do
            table.insert(ids, window.id)
        end
        return table.concat(ids, ",")
    ]])
    assert_eq(pills, "running#2")
end

--- a janela de logs, que qualquer janela abre, pede a própria pill; o título
--- longo entra cortado
function test_mini_apps__a_janela_de_logs_entra_na_barra()
    local tela = nova()
    local pill = tela:eval([[
        local Stores = require("infra/screen_stores")
        Stores.desktop.set("desktop_windows", {})
        require("handlers/shell/broadcasts").handle("mini_app_opened", {
            id = "log#1",
            view = "log",
            title = "Logs · um-servico-de-nome-bem-comprido · 01/01/2026",
        })
        local window = Stores.desktop.desktop_windows[1]
        local fits = tostring(utf8.len(window.title) <= 29)
        return window.id .. "|" .. window.icon .. "|" .. fits
    ]])
    assert_eq(pill, "log#1|assets/icons/terminal.svg|true")
end
