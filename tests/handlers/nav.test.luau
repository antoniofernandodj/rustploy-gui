--!nonstrict
-- Navegação da sidebar, abas e busca (handlers/shell/nav.luau), sem conexão.

local component = require("stores_de_tela").wrap(component)
local function nova()
    local tela = component("views/app.gv")
    tela:call("init")
    return tela
end

-- Um clique da sidebar: o comando é do ViewModel do shell.
local function sidebar(tela, acao)
    tela:set("screen", "shell")
    tela:vm("Shell"):call(acao)
end

--- a sidebar troca a visão e limpa o serviço selecionado
function test_visoes__a_sidebar_troca_a_visao_e_limpa_o_servico_selecionado()
    for acao, visao in
        {
            nav_deployments = "deployments",
            nav_running = "running",
            nav_monitoring = "monitoring",
            nav_schedules = "schedules",
            nav_ingress = "ingress",
            nav_runtime = "runtime",
            nav_support = "support",
        }
    do
        local tela = nova()
        tela:set("selected_service", "svc-1")
        sidebar(tela, acao)
        assert_eq(tela:get("view"), visao)
        assert_eq(tela:get("selected_service"), "")
    end
end

--- projetos também limpa o projeto selecionado
function test_visoes__projetos_tambem_limpa_o_projeto_selecionado()
    local tela = nova()
    tela:set("selected_project_id", "p1")
    sidebar(tela, "nav_projects")
    assert_eq(tela:get("view"), "projects")
    assert_eq(tela:get("selected_project_id"), "")
end

--- o Deploy Engine abre na aba da fila, sem pisar numa aba já escolhida
function test_visoes__o_deploy_engine_abre_na_aba_da_fila_sem_pisar_numa_aba()
    local tela = nova()
    sidebar(tela, "nav_deploy_engine")
    assert_eq(tela:get("view"), "deploy_engine")
    assert_eq(tela:get("deploy_engine_tab"), "fila")

    local outra = nova()
    outra:set("deploy_engine_tab", "historico")
    sidebar(outra, "nav_deploy_engine")
    assert_eq(outra:get("deploy_engine_tab"), "historico")
end

--- o Ingress abre na aba de domínios, sem pisar numa aba já escolhida
function test_visoes__o_ingress_abre_na_aba_de_dominios()
    local tela = nova()
    sidebar(tela, "nav_ingress")
    assert_eq(tela:get("view"), "ingress")
    assert_eq(tela:get("ingress_tab"), "domains")

    local outra = nova()
    outra:set("ingress_tab", "ports")
    sidebar(outra, "nav_ingress")
    assert_eq(outra:get("ingress_tab"), "ports")

    outra:set("screen", "shell")
    outra:vm("HomeIngress"):call("ingress_tab", "custom")
    assert_eq(outra:get("ingress_tab"), "custom")
end

--- as configurações abrem na aba web
function test_visoes__as_configuracoes_abrem_na_aba_web()
    local tela = nova()
    sidebar(tela, "nav_settings")
    assert_eq(tela:get("view"), "settings")
    assert_eq(tela:get("settings_tab"), "web")
end

--- ir para uma visão pelo módulo de navegação
function test_visoes__goto_view_vai_para_a_visao_pedida()
    local tela = nova()
    tela:eval([[ require("handlers/shell/nav").goto_view("runtime") ]])
    assert_eq(tela:get("view"), "runtime")
end

--- cada aba grava a sua chave
function test_abas_e_campos__cada_aba_grava_a_sua_chave()
    local tela = nova()
    tela:set("screen", "shell")
    tela:set("view", "project_services")
    tela:vm("ProjectServicesView"):call("project_tab", "jobs")
    tela:set("view", "deploy_engine")
    tela:vm("HomeDeployEngine"):call("deploy_engine_tab", "historico")
    tela:eval([[ require("handlers/shell/nav").deploy_tab("logs") ]])
    tela:set("view", "service")
    tela:vm("ServiceDetail"):call("tab", "domains")
    assert_eq(tela:get("tab"), "domains")
    tela:set("tab", "general")
    tela:vm("ServiceGeneralTab"):call("select_provider_tab", "github")
    assert_eq(tela:get("project_tab"), "jobs")
    assert_eq(tela:get("deploy_engine_tab"), "historico")
    assert_eq(tela:get("provider_tab"), "github")
end

-- Abre pelo caminho do clique, sem conexão (os fetch voltam cedo sem
-- `State.api`).
local function abre(tela, codigo)
    tela:eval(codigo)
end

-- Pelo gancho global, como o motor chama (Backspace, Alt+←, botão do mouse).
local function volta(tela)
    tela:call("on_back")
end

--- voltar reabre o projeto de onde se saiu, na mesma aba
function test_voltar__reabre_o_projeto_na_mesma_aba()
    local tela = nova()
    tela:set("screen", "shell")
    tela:set("view", "projects")
    abre(
        tela,
        [[
        require("handlers/projects/projects").open_project("prj_1", "secrets")
    ]]
    )
    assert_eq(tela:get("view"), "project_services")
    sidebar(tela, "nav_ingress")
    assert_eq(tela:get("view"), "ingress")
    volta(tela)
    assert_eq(tela:get("view"), "project_services")
    assert_eq(tela:get("selected_project_id"), "prj_1")
    assert_eq(tela:get("project_tab"), "secrets")
end

--- voltar reabre o serviço de onde se saiu, na mesma aba
function test_voltar__reabre_o_servico_na_mesma_aba()
    local tela = nova()
    tela:set("screen", "shell")
    tela:set("view", "projects")
    abre(
        tela,
        [[
        require("handlers/services/services").open_service("svc_1", "domains")
    ]]
    )
    assert_eq(tela:get("view"), "service")
    assert_eq(tela:get("tab"), "domains")
    sidebar(tela, "nav_runtime")
    assert_eq(tela:get("selected_service"), "")
    volta(tela)
    assert_eq(tela:get("view"), "service")
    assert_eq(tela:get("selected_service"), "svc_1")
    assert_eq(tela:get("tab"), "domains")
end

--- uma janela fechada pelo gerenciador (sem avisar) sai da barra de tarefas; a que dá sinal de vida fica
function test_mini_apps__a_janela_que_se_cala_sai_da_barra()
    local tela = nova()
    local pills = tela:eval([[
        local Stores = require("infra/screen_stores")
        local MiniApps = require("handlers/shell/mini_apps")
        Stores.desktop.set("desktop_windows", { { id = "infra#1" }, { id = "running#2" } })
        for _ = 1, 5 do
            MiniApps.check_windows()
            MiniApps.heard { id = "running#2", view = "running", title = "Em execução" }
        end
        local ids = {}
        for _, window in ipairs(Stores.desktop.desktop_windows) do
            table.insert(ids, window.id)
        end
        return table.concat(ids, ",")
    ]])
    assert_eq(pills, "running#2")
end

--- a pill tirada por engano volta no próximo sinal de vida; a de uma janela fechada de propósito, não
function test_mini_apps__a_pill_volta_se_a_janela_estava_viva()
    local tela = nova()
    local pills = tela:eval([[
        local Stores = require("infra/screen_stores")
        local MiniApps = require("handlers/shell/mini_apps")
        Stores.desktop.set("desktop_windows", { { id = "infra#1" }, { id = "running#2" } })
        for _ = 1, 3 do MiniApps.check_windows() end
        assert(#Stores.desktop.desktop_windows == 0)
        MiniApps.forget("running#2")
        MiniApps.heard { id = "infra#1", view = "infra", title = "Infra" }
        MiniApps.heard { id = "running#2", view = "running", title = "Em execução" }
        local ids = {}
        for _, window in ipairs(Stores.desktop.desktop_windows) do
            table.insert(ids, window.id)
        end
        return table.concat(ids, ",")
    ]])
    assert_eq(pills, "infra#1")
end
