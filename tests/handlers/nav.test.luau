--!nonstrict
-- Navegação da sidebar, abas e busca (handlers/shell/nav.luau), sem conexão.

local function nova()
    local tela = component("views/app.gv")
    tela:call("init")
    return tela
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
        tela:eval('require("handlers/shell/nav").' .. acao .. "()")
        assert_eq(tela:get("view"), visao)
        assert_eq(tela:get("selected_service"), "")
    end
end

--- projetos também limpa o projeto selecionado
function test_visoes__projetos_tambem_limpa_o_projeto_selecionado()
    local tela = nova()
    tela:set("selected_project_id", "p1")
    tela:eval([[ require("handlers/shell/nav").nav_projects() ]])
    assert_eq(tela:get("view"), "projects")
    assert_eq(tela:get("selected_project_id"), "")
end

--- o Deploy Engine abre na aba da fila, sem pisar numa aba já escolhida
function test_visoes__o_deploy_engine_abre_na_aba_da_fila_sem_pisar_numa_aba()
    local tela = nova()
    tela:eval([[ require("handlers/shell/nav").nav_deploy_engine() ]])
    assert_eq(tela:get("view"), "deploy_engine")
    assert_eq(tela:get("deploy_engine_tab"), "fila")

    local outra = nova()
    outra:set("deploy_engine_tab", "historico")
    outra:eval([[ require("handlers/shell/nav").nav_deploy_engine() ]])
    assert_eq(outra:get("deploy_engine_tab"), "historico")
end

--- o Ingress abre na aba de domínios, sem pisar numa aba já escolhida
function test_visoes__o_ingress_abre_na_aba_de_dominios()
    local tela = nova()
    tela:eval([[ require("handlers/shell/nav").nav_ingress() ]])
    assert_eq(tela:get("view"), "ingress")
    assert_eq(tela:get("ingress_tab"), "domains")

    local outra = nova()
    outra:set("ingress_tab", "ports")
    outra:eval([[ require("handlers/shell/nav").nav_ingress() ]])
    assert_eq(outra:get("ingress_tab"), "ports")

    outra:eval([[ require("handlers/shell/nav").ingress_tab("custom") ]])
    assert_eq(outra:get("ingress_tab"), "custom")
end

--- as configurações abrem na aba web
function test_visoes__as_configuracoes_abrem_na_aba_web()
    local tela = nova()
    tela:eval([[ require("handlers/shell/nav").nav_settings() ]])
    assert_eq(tela:get("view"), "settings")
    assert_eq(tela:get("settings_tab"), "web")
end

--- nav genérico vai para a visão pedida e ignora valor vazio
function test_visoes__nav_generico_vai_para_a_visao_pedida_e_ignora_valor()
    local tela = nova()
    tela:call("nav", "runtime")
    assert_eq(tela:get("view"), "runtime")
    tela:call("nav")
    assert_eq(tela:get("view"), "runtime")
end

--- cada aba grava a sua chave
function test_abas_e_campos__cada_aba_grava_a_sua_chave()
    local tela = nova()
    tela:eval([[ require("handlers/shell/nav").project_tab("jobs") ]])
    tela:eval([[ require("handlers/shell/nav").deploy_engine_tab("historico") ]])
    tela:eval([[ require("handlers/shell/nav").deploy_tab("logs") ]])
    tela:call("tab", "domains")
    tela:eval([[ require("handlers/shell/nav").select_provider_tab("github") ]])
    tela:eval([[ require("handlers/shell/nav").runtime_tab("images") ]])
    assert_eq(tela:get("project_tab"), "jobs")
    assert_eq(tela:get("deploy_engine_tab"), "historico")
    assert_eq(tela:get("deploy_tab"), "logs")
    assert_eq(tela:get("tab"), "domains")
    assert_eq(tela:get("provider_tab"), "github")
    assert_eq(tela:get("runtime_tab"), "images")
end

