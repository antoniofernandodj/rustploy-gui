--!nonstrict
-- Toda chave que uma tela LÊ tem de ser publicada por alguém. `tela:missing()`
-- devolve as que o markup lê e ninguém publicou; handler que escreve `total` e
-- markup que lê `{totall}` passa em todo teste de handler e deixa a tela
-- vazia.
--
-- O que sobra na lista de cada tela é conhecido e tem causa. Os conjuntos
-- abaixo são o contrato: o teste falha se uma chave NOVA aparecer (alguém leu
-- algo que ninguém publica) e também se uma ESPERADA sumir (passou a ser
-- publicada no init, ou deixou de ser lida — atualize a lista).
--
-- LIMITE: o snapshot do daemon chega por SSE (stream.luau::apply_snapshot é
-- local e só roda lá), então não dá para publicá-lo aqui. As chaves "do
-- snapshot" abaixo são só CONGELADAS: este teste prova que o markup depende
-- delas, não que o stream as escreve com o mesmo nome.

-- o motor publica o estado da janela
local Stores = require("stores_de_tela")
local component = Stores.wrap(component)
local MOTOR = { "glacier_window_maximized" }

-- Publicadas em connect()/apply_snapshot, depois do login.
local SESSAO = { "connected_server", "daemon_version" }

local function conjunto(...)
    local c = {}
    for _, lista in { ... } do
        for _, k in lista do
            c[k] = true
        end
    end
    return c
end

local function confere(tela, ...)
    local esperado = conjunto(...)
    -- um campo de store tem padrão declarado: nunca falta
    for nome in table.clone(esperado) do
        if Stores.e_campo(nome) then
            esperado[nome] = nil
        end
    end
    local obtido = conjunto(tela:missing())
    local novas, sumidas = {}, {}
    for k in obtido do
        if not esperado[k] then
            table.insert(novas, k)
        end
    end
    for k in esperado do
        if not obtido[k] then
            table.insert(sumidas, k)
        end
    end
    table.sort(novas)
    table.sort(sumidas)
    -- Duas asserções para a mensagem de falha nomear as chaves.
    assert_eq(novas, {}) -- lidas pelo markup e que ninguém publica
    -- esperadas, mas já publicadas (ou não lidas): atualize a lista
    assert_eq(sumidas, {})
end

local function app(visao)
    -- access_key semeado: o init pré-preencheria com o servidor salvo da
    -- máquina.
    local tela = component("views/app.gv", { access_key = "x" })
    tela:call("init")
    if visao then
        tela:set("screen", "shell")
        tela:set("view", visao)
    end
    return tela
end

--- a tela de login só espera o erro opcional e o estado da janela
function test_login__a_tela_de_login_so_espera_o_erro_opcional_e_o_estado_da()
    confere(app(), MOTOR, {})
end

--- deployments
function test_shell_cada_visao__deployments()
    confere(app("deployments"), MOTOR, SESSAO, {
        "daemon_uptime",
        "services_label", -- snapshot
        "deployments_message", -- só depois de "limpar finalizados"
    })
end

--- projects
function test_shell_cada_visao__projects()
    confere(app("projects"), MOTOR, SESSAO)
end

--- project_services
function test_shell_cada_visao__project_services()
    confere(app("project_services"), MOTOR, SESSAO, {
        "project_action_message",
        "project_can_delete",
        "project_loading",
        "project_tab",
    })
end

--- service
function test_shell_cada_visao__service()
    confere(app("service"), MOTOR, SESSAO, {
        "api_url", -- gravada ao conectar (connect)
        "daemon_uptime",
        "services_label",
        "service_action_message",
        "service_can_migrate",
        -- aba Databases: servidor ou consumidor (load_shared_state)
        "service_databases_tab",
        "service_deploy_running",
        -- só depois de gravar (o campo é o header)
        "service_description_message",
        "service_error",
        "service_project",
        "service_project_id",
        "service_status_color",
        "service_status_label",
        "service_warm_reason",
        "service_warm_visible",
        "tab",
    })
end

--- running
function test_shell_cada_visao__running()
    confere(app("running"), MOTOR, SESSAO, { "running_count" })
end

--- monitoring
function test_shell_cada_visao__monitoring()
    confere(app("monitoring"), MOTOR, SESSAO, {
        "host_cpu",
        "host_disk",
        "host_load",
        "host_memory",
    })
end

--- ingress
function test_shell_cada_visao__ingress()
    confere(
        app("ingress"),
        MOTOR,
        SESSAO,
        -- a aba vem do store (`ingress_tab`), que é computed: `missing()` não
        -- roda computed, então não entra em aba nenhuma
        {}
    )
end

--- deploy_engine
function test_shell_cada_visao__deploy_engine()
    confere(app("deploy_engine"), MOTOR, SESSAO, {
        "deploy_engine_queued_count",
        "deploy_engine_tab",
        "deploy_engine_uptime",
    })
end

--- runtime
function test_shell_cada_visao__runtime()
    confere(
        app("runtime"),
        MOTOR,
        SESSAO,
        { "runtime_containers_count", "runtime_tab" }
    )
end

--- settings
function test_shell_cada_visao__settings()
    confere(app("settings"), MOTOR, SESSAO, { "settings_tab" })
end

--- schedules
function test_shell_cada_visao__schedules()
    confere(app("schedules"), MOTOR, SESSAO)
end

--- support
function test_shell_cada_visao__support()
    confere(app("support"), MOTOR, SESSAO)
end

-- A janela não tem script: o que ela prepara ao abrir é o `init` do
-- ViewModel do corpo, que roda quando a tela é desenhada.
local function janela(caminho, ctx_inicial)
    local tela = component(caminho, ctx_inicial)
    tela:render()
    return tela
end

--- logs ao vivo
function test_janelas_auxiliares__logs_ao_vivo()
    confere(janela("views/log_window/log_window.screen.gv"), MOTOR)
end

--- novo job
function test_janelas_auxiliares__novo_job()
    confere(
        janela("views/new_job_window/new_job_window.screen.gv"),
        { "api_url", "api_token" }
    )
end

--- novo serviço (com o projeto-alvo semeado pelo open_window)
function test_janelas_auxiliares__novo_servico_com_o_projeto_alvo_semeado()
    confere(
        janela(
            "views/new_service_window/new_service_window.screen.gv",
            { new_service_project_name = "loja", new_service_templates = "[]" }
        ),
        {}
    )
end

--- novo projeto
function test_janelas_auxiliares__novo_projeto()
    -- O motor lê `<error_prefix><campo>` de TODO form_control, mesmo sem
    -- `rules` (aqui a descrição é opcional) — uma leitura interna, não
    -- esquecimento do app. Desde a 0.1.67 todo form declara
    -- `error_prefix = error_` (antes o motor lia `erro_`), e com isso a chave
    -- de erro de um campo COM `rules` (error_new_project_name) passa a ser a
    -- que o próprio motor publica — sai da lista; fica só a da descrição, sem
    -- regras.
    confere(janela("views/new_project_form/new_project_form.screen.gv"), {})
end

--- novo token do registry
function test_janelas_auxiliares__novo_token_do_registry()
    -- error_new_registry_token_name saiu da lista na 0.1.69: com o
    -- `error_prefix = error_` do form, é a chave que o motor publica.
    confere(
        janela(
            "views/new_registry_token_window/"
                .. "new_registry_token_window.screen.gv"
        ),
        {}
    )
end

--- exportar serviço
function test_janelas_auxiliares__exportar_servico()
    local path = "views/service_export_window/service_export_window.screen.gv"
    -- sem script: o estado é do ViewModel do corpo
    confere(
        component(path, { export_plan = "{}", export_service_id = "s" }),
        {}
    )
end
