--!nonstrict
-- O que a tela MOSTRA, não só o estado que os handlers escrevem. Cada teste
-- monta a tela com dados de exemplo (a forma que o `format/*.luau` produz),
-- avalia o markup e confere a árvore avaliada: sobe sem erro, tem o texto e o
-- botão certos, esconde o que deve esconder, e o estilo resolvido na largura
-- da janela.
--
-- `tela:render()` reavalia a tela do zero com o estado de agora e LANÇA se o
-- markup ou um import estiver quebrado — é o "sobe sem erro" de cada passo.
--
-- LIMITE: avalia, não desenha. Um widget que o iced recusa na construção só
-- aparece no `make run`. O que depende do manifesto (`app(...)`: título e
-- tamanho das janelas, fontes) e da estrutura dos arquivos fica em
-- `tests/app_manifest.rs`.

-- O init do app pré-preencheria `access_key` com o servidor salvo da máquina.
local component = require("stores_de_tela").wrap(component)
local function app(visao, extra)
    local tela = component("views/app.gv", { access_key = "x" })
    tela:call("init")
    if visao then
        tela:set("screen", "shell")
        tela:set("view", visao)
    end
    for k, v in extra or {} do
        tela:set(k, v)
    end
    return tela
end

-- Avalia a tela com o estado de agora; lança se o markup estiver quebrado.
local function rende(tela)
    assert_not_nil(tela:render())
end

local function seta(tela, dados)
    for k, v in dados do
        tela:set(k, v)
    end
end

local function tem_trecho(lista, trecho)
    for _, t in lista do
        if string.find(t, trecho, 1, true) then
            return true
        end
    end
    return false
end

local function contagem(lista, esperados)
    local n = 0
    for _, t in lista do
        if table.find(esperados, t) then
            n += 1
        end
    end
    return n
end

local SEMANA = {
    { id = "0", label = "Seg" },
    { id = "1", label = "Ter" },
    { id = "2", label = "Qua" },
    { id = "3", label = "Qui" },
    { id = "4", label = "Sex" },
    { id = "5", label = "Sáb" },
    { id = "6", label = "Dom" },
}

-- ── o app e as janelas ──────────────────────────────────────────────────────

--- o app e todos os imports carregam (uma view quebrada, mesmo não usada,
--- falha aqui)
function test_o_app_todo_carrega()
    assert_renders("views/app.gv")
end

--- cada janela auxiliar carrega por conta própria
function test_cada_janela_auxiliar_carrega()
    each({
        { "views/new_project_form/new_project_form.screen.gv" },
        { "views/new_job_window/new_job_window.screen.gv" },
        { "views/log_window/log_window.screen.gv" },
        { "views/new_service_window/new_service_window.screen.gv" },
        {
            "views/new_registry_token_window/"
                .. "new_registry_token_window.screen.gv",
        },
        { "views/service_export_window/service_export_window.screen.gv" },
    }, function(caminho)
        assert_renders(caminho)
    end)
end

--- a tela de login aparece sem sessão
function test_login_renderiza()
    local tela = app()
    rende(tela)
    assert_true(#tela:buttons() > 0)
end

--- todas as visões do shell avaliam
function test_visoes_do_shell()
    each({
        { "deployments" },
        { "projects" },
        { "service" },
        { "monitoring" },
        { "ingress" },
        { "runtime" },
        { "settings" },
        { "schedules" },
        { "support" },
        { "explorer" },
    }, function(visao)
        rende(app(visao))
    end)
end

--- o Explorador mostra a árvore e a lista da pasta escolhida
function test_explorador_renderiza()
    local tela = app("explorer")
    seta(tela, {
        ["store.explorer.explorer_nodes"] = {
            {
                id = "p:loja",
                kind = "project",
                name = "loja",
                svg = "assets/icons/ex-folder-open.svg",
                hue = "accent",
                tone = "none",
                depth = 0,
                chevron = "assets/icons/ex-chevron-down.svg",
                selected = true,
                strong = true,
                sep = false,
            },
            {
                id = "p:loja/s:api",
                kind = "service",
                name = "api",
                svg = "assets/icons/ex-file.svg",
                hue = "muted",
                tone = "ok",
                depth = 1,
                chevron = "",
                selected = false,
                strong = false,
                sep = false,
            },
        },
        ["store.explorer.explorer_open"] = "p:loja",
        ["store.explorer.explorer_selected"] = "p:loja",
        ["store.explorer.explorer_title"] = "loja",
        ["store.explorer.explorer_crumb"] = "loja",
        ["store.explorer.explorer_rows"] = {
            {
                id = "p:loja/s:api",
                kind = "service",
                name = "api",
                icon = "assets/icons/ex-file.svg",
                hue = "muted",
                type = "serviço",
                status = "Running",
                tone = "ok",
                detail = "",
                caption = "serviço · Running",
            },
        },
        ["store.explorer.explorer_row"] = "p:loja/s:api",
        ["store.explorer.explorer_summary"] = "Projeto de origem · 1 item(ns)",
        ["store.explorer.explorer_status"] = "api · serviço · Running",
        ["store.explorer.explorer_status_tone"] = "ok",
        ["store.explorer.explorer_can_logs"] = true,
        ["store.explorer.explorer_deploy_action"] = "deploy",
        ["store.explorer.explorer_deploy_label"] = "Fazer deploy",
    })
    rende(tela)
    assert_has_text(tela, "loja")
    assert_has_text(tela, "api · serviço · Running")
    assert_has_text(tela, "Fazer deploy")
    -- e a mesma pasta em detalhes
    seta(tela, { ["store.explorer.explorer_mode"] = "details" })
    rende(tela)
    assert_has_text(tela, "Running")
end

--- o botão direito numa linha da lista traz o menu do tipo dela: cada uma
--- das quatro células de texto leva o menu (o botão direito vale na linha
--- inteira). A árvore de teste não expõe rótulo nem ação de um item de menu;
--- o que cada ação faz está em tests/handlers/explorer.test.luau.
function test_explorador_menu_de_botao_direito()
    local function conta(linhas, modo)
        local tela = app("explorer")
        seta(tela, {
            ["store.explorer.explorer_mode"] = modo or "details",
            ["store.explorer.explorer_rows"] = linhas,
        })
        rende(tela)
        return #tela:find_all { kind = "ContextMenu" },
            #tela:find_all { kind = "MenuItem" }
    end
    local function itens_de_menu(tipo, modo)
        -- A árvore e a parte vazia têm menu próprio: desconta os dois.
        local menus_vazia, itens_vazia = conta({}, modo)
        local menus, itens = conta({
            {
                id = "projects/p:loja/x",
                kind = tipo,
                name = "x",
                short_name = "x",
                tile_name = "x",
                short_detail = "",
                detail_tip = "",
                has_content = false,
                selected = false,
                icon = "assets/icons/ex-file.svg",
                hue = "muted",
                type = "",
                status = "",
                tone = "none",
                detail = "",
                caption = "",
            },
        }, modo)
        -- detalhes: um menu em cada uma das quatro células; ícones: um só.
        menus -= menus_vazia
        assert_eq(menus, if modo == "icons" then 1 else 4)
        return (itens - itens_vazia) / menus
    end
    local esperado = {
        service = 14,
        infra_item = 13,
        project = 11,
        environment = 11,
        infra_link = 3,
        job = 13,
        infra_category = 3,
        system = 2,
    }
    for tipo, quantos in esperado do
        assert_eq(itens_de_menu(tipo), quantos)
        assert_eq(itens_de_menu(tipo, "icons"), quantos)
    end
end

-- ── janelas auxiliares ──────────────────────────────────────────────────────

local function janela(caminho, dados)
    local base = { api_url = "http://localhost", api_token = "t" }
    for k, v in dados or {} do
        base[k] = v
    end
    return component(caminho, base)
end

--- janela Novo projeto
function test_janela_novo_projeto_renderiza()
    rende(janela("views/new_project_form/new_project_form.screen.gv"))
end

--- janela Novo job, em cada passo, e o formulário
function test_janela_novo_job_passos_e_recorrencias()
    local tela = janela("views/new_job_window/new_job_window.screen.gv", {
        new_job_projects = { { id = "prj_1", name = "acme" } },
        new_job_services_all = {
            { id = "svc_1", name = "web", project_id = "prj_1" },
        },
    })
    rende(tela)
    local assistente = tela:vm("NewJobWizard")

    assistente:call("pick_project", "prj_1")
    rende(tela)

    assistente:call("pick_service", "svc_1")
    seta(tela, { weekdays = SEMANA })
    rende(tela)

    local form = component("views/components/job_form/job_form.component.gv", {
        mode = "new",
        weekdays = SEMANA,
    })
    rende(form)
end

--- janela de logs ao vivo
function test_janela_de_logs_renderiza()
    local tela = janela("views/log_window/log_window.screen.gv", {
        log_window_title = "Logs · api",
        log_window_stream_url = "/api/services/svc1/logs",
        log_window_seed = {
            {
                stream = "Stdout",
                line = "hello",
                timestamp = "2026-07-10T23:00:00Z",
            },
        },
    })
    rende(tela)
end

local function wizard(dados)
    local base = {
        selected_project_id = "p1",
        new_service_project_name = "demo",
        new_service_database_has_dbname = true,
        new_service_database_has_user = true,
        new_service_database_has_rootpw = true,
        new_service_database_has_replica = true,
        new_service_databases = {
            { id = "postgres", label = "PostgreSQL", image = "postgres:18" },
        },
        new_service_templates = {
            {
                id = "forgejo",
                name = "Forgejo",
                description = "git",
                logo = "assets/blueprint-logos/forgejo/forgejo.svg",
                logo_kind = "svg",
            },
            {
                id = "wordpress",
                name = "WordPress",
                description = "cms",
                logo = "assets/blueprint-logos/wordpress/wordpress.png",
                logo_kind = "img",
            },
        },
        new_service_template_vars = {
            { idx = "0", label = "Domínio", placeholder = "x" },
        },
    }
    for k, v in dados or {} do
        base[k] = v
    end
    return janela(
        "views/new_service_window/new_service_window.screen.gv",
        base
    )
end

--- wizard Novo serviço, em cada passo
function test_janela_novo_servico_passos()
    local tela = wizard()
    for _, passo in
        {
            "pick_type",
            "pick_db",
            "app_form",
            "db_form",
            "compose_form",
            "pick_template",
            "template_form",
            "import_form",
        }
    do
        tela:set("new_service_step", passo)
        rende(tela)
    end
end

--- o que se digita numa variável do template chega ao WizardCreate, na ordem
--- declarada (o valor mora no store do formulário, não numa chave por
--- variável)
function test_janela_novo_servico_valor_da_variavel_chega_ao_create()
    local tela = wizard({ new_service_step = "template_form" })
    rende(tela)
    tela:vm("TemplateVar"):call("type_value", "loja.com")
    tela:eval([[
        local State = require("infra/state")
        local Stores = require("infra/screen_stores")
        Stores.selection_project.set { selected_project_id = "p1" }
        State.session.new_service_template_id = "forgejo"
        State.api = {
            rpc_checked = function(_, command)
                State.valores =
                    json.encode(command.WizardCreate.template_values)
                return false, "fora do teste"
            end,
        }
        require("handlers/services/wizard").create({ name = "git" })
    ]])
    assert_eq(
        tela:eval([[ return require("infra/state").valores ]]),
        '["loja.com"]'
    )
end

--- passo Importar, na tela do relatório (todas as listas e ramos preenchidos)
function test_janela_novo_servico_relatorio_de_importacao()
    local tela = wizard({
        new_service_step = "import_form",
        import_report = true,
        import_file = "api.rustploy-service.yml",
        import_conflict = true,
        import_has_warnings = true,
        import_warnings = { { text = "• Domínios trazidos: a.tech." } },
        import_has_service_missing = true,
        import_has_project_missing = true,
        import_has_secret_missing = true,
        import_missing_provider = "github-acme",
        import_providers = { { id = "gp_1", label = "github", mark = "○" } },
        import_has_project_env = true,
        import_project_env = {
            {
                key = "REDIS_URL",
                info = "em conflito",
                can_choose = true,
                choice = "manter a do projeto",
            },
            {
                key = "SENTRY",
                info = "secret · igual",
                can_choose = false,
                choice = "x",
            },
        },
    })
    rende(tela)
end

--- janela Exportar serviço: renderiza com o plano semeado
function test_janela_exportar_servico_renderiza()
    local tela = component(
        "views/service_export_window/service_export_window.screen.gv",
        {
            export_service_id = "svc_1",
            export_plan = {
                service_name = "api",
                project_name = "Flow",
                service_env = {
                    { key = "CACHE", is_secret = false, suggested = false },
                },
                project_env = {
                    { key = "REDIS_URL", is_secret = false, suggested = true },
                    {
                        key = "NAO_LEVAR",
                        is_secret = false,
                        suggested = false,
                    },
                    { key = "SENTRY", is_secret = true, suggested = false },
                },
            },
        }
    )
    rende(tela)
    assert_true(#tela:buttons() > 0)
end

-- ── deploy engine ───────────────────────────────────────────────────────────

--- as três abas do Deploy Engine, com fila, execução (stepper + popup) e
--- histórico
function test_deploy_engine_abas()
    local tela = app("deploy_engine", {
        deploy_engine_tab = "fila",
        deploy_engine_queued_count = 2,
        deploy_engine_paused = true,
        deploy_engine_queued = {
            {
                deployment_id = "dep_1",
                pos = "1",
                service = "api",
                project = "acme",
            },
            {
                deployment_id = "dep_2",
                pos = "2",
                service = "worker",
                project = "acme",
            },
        },
    })
    rende(tela)

    seta(tela, {
        deploy_engine_tab = "executando",
        deploy_engine_active_count = 1,
        deploy_engine_active = {
            {
                service = "api",
                project = "acme",
                state_label = "BUILDING",
                state_kind = "info",
                steps = {
                    { text = "✓ Fila", status = "done" },
                    { text = "● Obter", status = "current" },
                    { text = "○ Live", status = "pending" },
                },
                total = "10s",
                phase = "4s",
                service_id = "svc_1",
            },
        },
        deploy_engine_detail_open = true,
        deploy_engine_detail_title = "api",
        deploy_engine_detail_steps = {
            { text = "✓ Fila", status = "done" },
            { text = "✕ Obter", status = "failed" },
        },
        deploy_engine_detail_rows = {
            { label = "Pending", kind = "ok", dur = "2s", msg = "" },
            {
                label = "Failed",
                kind = "bad",
                dur = "—",
                msg = "build quebrou",
            },
        },
    })
    rende(tela)

    tela:set("deploy_engine_tab", "historico")
    rende(tela)
end

--- portas do host na tela de ingress
function test_ingress_portas_do_host()
    local tela = app("ingress", {
        ingress_tab = "ports",
        host_ports_count = 1,
        host_ports = {
            {
                service = "web",
                project = "acme",
                host_port = "8081",
                container_port = "80",
                tls = "HTTPS",
                url = "https://rp.exemplo.com:8081",
                tls_url = "https://rp.exemplo.com:8081",
            },
        },
    })
    rende(tela)

    -- as outras duas abas
    tela:set("ingress_tab", "domains")
    rende(tela)
    tela:set("ingress_tab", "custom")
    rende(tela)
end

-- ── runtime ─────────────────────────────────────────────────────────────────

-- As listas das quatro primeiras abas são `state` do ViewModel de cada uma
-- (vêm do snapshot); o teste as grava direto, já com a aba montada.
local LINHAS_RUNTIME = {
    containers = {
        vm = "RuntimeContainersTab",
        campo = "runtime_containers",
        linhas = {
            {
                id_full = "c1",
                name = "rp_api_live",
                image = "acme/api:latest",
                owner = "acme / api",
                state_kind = "ok",
                state_label = "running",
                can_remove = false,
            },
        },
    },
    images = {
        vm = "RuntimeImagesTab",
        campo = "runtime_images",
        linhas = {
            {
                id_full = "i1",
                tags = "acme/api:latest",
                owner = "acme / api",
                size = "120 MB",
                created = "12/07",
                in_use_kind = "ok",
                in_use_label = "EM USO",
            },
        },
    },
    volumes = {
        vm = "RuntimeVolumesTab",
        campo = "runtime_volumes",
        linhas = {
            {
                name = "pgdata",
                owner = "—",
                size = "1.2 GB",
                in_use_kind = "ok",
                in_use_label = "EM USO",
            },
        },
    },
    networks = {
        vm = "RuntimeNetworksTab",
        campo = "runtime_networks",
        linhas = {
            {
                name = "rp_net_acme",
                owner = "acme",
                in_use_kind = "ok",
                in_use_label = "EM USO",
            },
        },
    },
}

--- abre a aba do Runtime e, nas que têm lista do snapshot, grava as linhas no
--- ViewModel dela
local function mostra_aba(tela, aba)
    tela:set("runtime_tab", aba)
    tela:render()
    local lista = LINHAS_RUNTIME[aba]
    if lista then
        tela:vm(lista.vm):set(lista.campo, json.encode(lista.linhas))
    end
end

local function runtime()
    return app("runtime", {
        runtime_containers_count = 1,
        runtime_images_count = 1,
        runtime_volumes_count = 1,
        runtime_networks_count = 1,
        registry_status_label = "ativo em 127.0.0.1:5100",
        registry_status_enabled = true,
        registry_storage_human = "340 MB",
        registry_repos_count = 1,
        registry_repos = {
            { name = "acme/api", tag_count = "3", size = "340 MB" },
        },
        registry_tokens_count = "1",
        registry_tokens = {
            { name = "ci", scope = "pull", created = "12/07" },
        },
        registry_selected_repo = "",
        registry_tags_loading = false,
        registry_tags_count = 0,
        registry_tags = json.array({}),
    })
end

--- cada aba do Runtime avalia
function test_runtime_cada_aba()
    local tela = runtime()
    local abas = { "containers", "images", "volumes", "networks", "registry" }
    for _, aba in abas do
        mostra_aba(tela, aba)
        rende(tela)
    end
end

--- a célula da tabela sai avaliada com a linha (`@c.name`), não só o cabeçalho
function test_runtime_a_celula_da_linha_e_avaliada()
    local tela = runtime()
    mostra_aba(tela, "containers")
    assert_has_text(tela, "rp_api_live")
end

--- a ordenação da tabela mora no store (`::sort = @runtime_volumes_sort`): o
--- que está gravado lá decide a ordem das linhas
function test_runtime_a_ordenacao_da_tabela_vem_do_store()
    local tela = runtime()
    mostra_aba(tela, "volumes")
    local vm = tela:vm("RuntimeVolumesTab")
    vm:set(
        "runtime_volumes",
        json.encode({
            {
                name = "alfa",
                owner = "—",
                size = "1 MB",
                in_use_kind = "ok",
                in_use_label = "EM USO",
            },
            {
                name = "beta",
                owner = "—",
                size = "2 MB",
                in_use_kind = "ok",
                in_use_label = "EM USO",
            },
        })
    )
    local function ordem()
        tela:render()
        local alfa, beta
        for i, texto in tela:texts() do
            if texto == "alfa" then
                alfa = i
            end
            if texto == "beta" then
                beta = i
            end
        end
        assert_not_nil(alfa)
        assert_not_nil(beta)
        return if alfa < beta then "alfa,beta" else "beta,alfa"
    end
    tela:set("runtime_volumes_sort", "name asc")
    assert_eq(ordem(), "alfa,beta")
    tela:set("runtime_volumes_sort", "name desc")
    assert_eq(ordem(), "beta,alfa")
end

--- o registry com um repositório selecionado lista as tags
function test_runtime_registry_com_repositorio_selecionado()
    local tela = runtime()
    seta(tela, {
        runtime_tab = "registry",
        registry_selected_repo = "acme/api",
        registry_tags_count = 1,
        registry_tags = {
            {
                tag = "latest",
                size = "120 MB",
                created = "12/07",
                digest_short = "sha256:abcd1234",
            },
        },
    })
    rende(tela)
end

-- ── jobs agendados ──────────────────────────────────────────────────────────

local JOB_PARADO = {
    {
        id = "job_1",
        name = "backup-db",
        name_full = "backup-db",
        owner = "acme / postgres",
        recurrence = "a cada 6h",
        enabled = true,
        enabled_label = "Pausar",
        running = false,
        last_run_label = "ok",
        last_run_kind = "ok",
        last_run_id = "jrun_1",
        next_run_at = "12/07 03:00",
        is_warm = false,
        is_warming = false,
        warm_label = "frio",
        warm_kind = "muted",
        warm_reason = "nunca aquecido",
        warmed_at_label = "",
    },
}

local JOB_RODANDO = {
    {
        id = "job_1",
        name = "backup-db",
        name_full = "backup-db",
        owner = "acme / postgres",
        recurrence = "a cada 6h",
        enabled = false,
        enabled_label = "Ativar",
        running = true,
        last_run_label = "rodando…",
        last_run_kind = "warn",
        last_run_id = "jrun_2",
        next_run_at = "—",
        is_warm = true,
        is_warming = false,
        warm_label = "quente",
        warm_kind = "ok",
        warm_reason = "",
        warmed_at_label = "12/07 03:00",
    },
}

-- Uma fileira da grade com os campos que o card de job recebe.
local function grade(job)
    return {
        {
            cards = {
                {
                    id = job[1].id,
                    name = job[1].name,
                    owner = job[1].owner,
                    recurrence = job[1].recurrence,
                    has_recurrence = true,
                    next_run_at = job[1].next_run_at,
                    enabled = job[1].enabled,
                    running = job[1].running,
                    last_run_id = job[1].last_run_id,
                    last_run_label = job[1].last_run_label,
                    last_run_kind = job[1].last_run_kind,
                    warm_label = job[1].warm_label,
                    warm_kind = job[1].warm_kind,
                    warm_reason = job[1].warm_reason,
                    is_warm = job[1].is_warm,
                },
            },
        },
    }
end

local function grade_um(job)
    return json.encode({ job })
end

--- job parado: estado frio e as ações no card — menos cancelar
function test_agenda_job_parado()
    local tela =
        app("schedules", { jobs_count = 1, jobs_grid = grade(JOB_PARADO) })
    assert_has_text(tela, "◐ frio")
    assert_has_text(tela, "nunca aquecido")
    for _, botao in { "▶", "‖", "◐", "≡", "✕", "Open  ›" } do
        assert_has_button(tela, botao)
    end
    assert_no_button(tela, "■")
end

--- job rodando e pausado: cancelável, retomável, sem rodar de novo
function test_agenda_job_rodando()
    local tela =
        app("schedules", { jobs_count = 1, jobs_grid = grade(JOB_RODANDO) })
    assert_has_text(tela, "◐ quente")
    for _, botao in { "■", "⏵", "↻" } do
        assert_has_button(tela, botao)
    end
    assert_no_button(tela, "▶")
end

-- ── projeto ─────────────────────────────────────────────────────────────────

local function projeto()
    return app("project_services", {
        project_loading = false,
        project_env = {
            { key = "__c0", value = "# comentário", kind = "comment" },
            {
                key = "A_VERY_LONG_ENVIRONMENT_VARIABLE_NAME_"
                    .. "THAT_SHOULD_BE_TRUNCATED",
                key_display = "A_VERY_LONG_ENVIRONMENT_VARIABLE_NAME_TH…",
                value = "x",
                kind = "plain",
            },
        },
        project_jobs_count = 1,
        project_jobs_grid = grade(JOB_PARADO),
        project_secrets_count = 1,
        project_secrets = {
            { name = "GITHUB_TOKEN", name_display = "GITHUB_TOKEN" },
        },
    })
end

--- cada aba do projeto avalia
function test_projeto_cada_aba()
    local tela = projeto()
    for _, aba in { "services", "env", "secrets", "jobs" } do
        tela:set("project_tab", aba)
        rende(tela)
    end
end

--- as abas Variáveis e Secrets mostram o conteúdo (o contador "Secrets (2)"
--- aparecia, mas a área da aba ficava vazia — ver
--- docs/plano-abas-variaveis-secrets-vazias.md no agregador)
function test_projeto_abas_variaveis_e_secrets_mostram_o_conteudo()
    local tela = projeto()
    tela:set("project_tab", "secrets")
    assert_has_text(tela, "New secret")
    assert_has_button(tela, "Save secret")
    tela:set("project_tab", "env")
    assert_has_text(tela, "# comentário")
end

--- a aba Jobs do projeto mostra o estado e as ações
function test_projeto_aba_jobs_mostra_estado_e_acoes()
    local tela = projeto()
    tela:set("project_tab", "jobs")
    assert_has_text(tela, "◐ frio")
    for _, botao in { "◐", "Open  ›", "✕" } do
        assert_has_button(tela, botao)
    end
end

--- variáveis em modo secret, e sem nenhum secret cadastrado
function test_projeto_env_em_modo_secret_e_sem_secrets()
    local tela = projeto()
    seta(tela, { project_tab = "env" })
    rende(tela)
    tela:vm("AddEnvForm"):set("from_secret", true)
    seta(tela, { project_secrets_count = 0, project_secrets = json.array({}) })
    for _, aba in { "env", "secrets" } do
        tela:set("project_tab", aba)
        rende(tela)
    end
end

--- linha editável no lugar: chave e valor são campos ligados às chaves da
--- PRÓPRIA linha; o OK só aparece depois de mexer; "usar secret" troca o campo
--- do valor pela lista de secrets
function test_projeto_linha_editavel_no_lugar()
    local tela = projeto()
    tela:set("project_tab", "env")
    tela:eval([[
        require("handlers/projects/env_rows").publish("project", json.encode({
            {
                key = "A",
                key_display = "A",
                value = "x",
                kind = "plain",
                secret_name = "",
            },
            {
                key = "S",
                key_display = "S",
                value = "🔒 secret:GITHUB_TOKEN",
                kind = "secret",
                secret_name = "GITHUB_TOKEN",
            },
        }))
    ]])
    local chaves =
        tela:find_all({ kind = "textinput", class = "env__inline-key" })
    assert_eq(#chaves, 2)
    assert_eq(tela:vm("EnvRow", 1):get("key"), "A")
    assert_eq(tela:vm("EnvRow", 2):get("key"), "S")
    local valores =
        tela:find_all({ kind = "textinput", class = "env__inline" })
    assert_eq(
        #valores,
        1,
        "a variável secret mostra a lista, não o campo do valor"
    )
    assert_eq(tela:vm("EnvRow", 1):get("value"), "x")
    assert_eq(#tela:find_all({ class = "env__secret-select" }), 1)
    assert_eq(
        #tela:find_all({ kind = "checkbox", class = "env__use-secret" }),
        3,
        "2 linhas + o form de adicionar"
    )
    assert_false(
        tem_trecho(tela:buttons(), "OK"),
        "sem alteração não há OK"
    )

    tela:vm("EnvRow", 1):set("value", "y")
    rende(tela)
    assert_true(tem_trecho(tela:buttons(), "OK"), "depois de mexer falta o OK")
    assert_eq(tela:vm("EnvRow", 1):get("value"), "y")
end

--- projeto: botões de mover (🔒 ↓ nas variáveis em claro, 🔓 nas que apontam
--- para secret e nos secrets)
function test_projeto_movimentos_entre_escopos()
    local tela = projeto()
    seta(tela, {
        project_tab = "env",
        project_service_options = '[{"id":"svc1","display":"db"}]',
        project_env = {
            {
                key = "A",
                key_display = "A",
                value = "x",
                kind = "plain",
                secret_name = "",
            },
            {
                key = "B",
                key_display = "B",
                value = "🔒 secret:B",
                kind = "secret",
                secret_name = "B",
            },
        },
    })
    local botoes = tela:buttons()
    assert_true(
        tem_trecho(botoes, "🔒"),
        "variável em claro sem o botão → secret"
    )
    assert_true(
        tem_trecho(botoes, "↓"),
        "variável em claro sem o botão → serviço"
    )
    assert_true(
        tem_trecho(botoes, "🔓"),
        "variável que aponta para secret sem o botão → variável"
    )
    -- aba Secrets: 🔓 e ↓ em cada secret
    tela:set("project_tab", "secrets")
    local botoes_secrets = tela:buttons()
    assert_true(
        tem_trecho(botoes_secrets, "🔓"),
        "secret sem o botão → variável"
    )
    assert_true(
        tem_trecho(botoes_secrets, "↓"),
        "secret sem o botão → serviço"
    )
end

--- projeto: "Mover para o serviço" só aparece com algum secret na lista (sem
--- nenhum, era um seletor de destino para coisa nenhuma, acima do formulário)
function test_projeto_secrets_mover_so_com_secret()
    local Format = require("presentation/format")
    local tela = projeto()
    seta(tela, {
        project_tab = "secrets",
        project_secrets = json.array({}),
        project_secrets_count = 0,
    })
    rende(tela)
    assert_true(
        not tem_trecho(tela:texts(), "Move to service"),
        "seletor de destino sem nenhum secret"
    )
    assert_true(
        tem_trecho(tela:texts(), "New secret"),
        "rótulo do formulário"
    )
    seta(tela, {
        project_secrets = Format.secret_rows({ "TOKEN" }, "project", {}),
        project_secrets_count = 1,
    })
    rende(tela)
    assert_true(
        tem_trecho(tela:texts(), "Move to service"),
        "seletor de destino ausente com secret"
    )
end

--- projeto: secret escondido mostra 👁 e "encrypted"; revelado mostra o valor,
--- 🙈 e copiar
function test_projeto_secret_ver_valor()
    local Format = require("presentation/format")
    local tela = projeto()
    seta(tela, {
        project_tab = "secrets",
        project_secrets = Format.secret_rows({ "TOKEN" }, "project", {}),
        project_secrets_count = 1,
    })
    assert_true(
        tem_trecho(tela:buttons(), "👁"),
        "botão de ver valor ausente"
    )
    assert_true(
        not tem_trecho(tela:buttons(), "🙈"),
        "botão de esconder não devia aparecer"
    )
    assert_true(
        tem_trecho(tela:texts(), "encrypted"),
        "rótulo encrypted ausente"
    )
    seta(tela, {
        project_secrets = Format.secret_rows(
            { "TOKEN" },
            "project",
            { ["project:TOKEN"] = "valor-revelado" }
        ),
    })
    assert_true(
        tem_trecho(tela:texts(), "valor-revelado"),
        "valor revelado ausente"
    )
    assert_true(
        tem_trecho(tela:buttons(), "🙈"),
        "botão de esconder ausente"
    )
    assert_true(tem_trecho(tela:buttons(), "📋"), "botão de copiar ausente")
    assert_true(
        not tem_trecho(tela:buttons(), "👁"),
        "botão de ver não devia aparecer"
    )
end

-- ── configurações ───────────────────────────────────────────────────────────

--- Settings: menu vertical (lista à esquerda), um item ativo, clicar troca a
--- seção
function test_configuracoes_menu_vertical()
    local tela = app("settings", { settings_tab = "web" })
    rende(tela)
    local itens = tela:find_all({ class = "settings__nav-item" })
    local ativos = tela:find_all({ class = "settings__nav-item--active" })
    assert_eq(#ativos, 1, "um item ativo só")
    assert_true(#itens + #ativos >= 9, "faltam itens no menu")
    assert_eq(
        #tela:find_all({ kind = "tabbar" }),
        0,
        "a barra de abas horizontal voltou"
    )
    tela:vm("HomeSettings"):call("settings_tab_pick", "updates")
    assert_eq(tela:get("settings_tab"), "updates")
    rende(tela)
    assert_eq(#tela:find_all({ class = "settings__nav-item--active" }), 1)
end

--- Settings: abaixo de 1100px de janela o menu vertical some e as seções
--- viram abas acima do conteúdo (o formulário era esmagado ao lado do menu)
function test_configuracoes_abas_quando_estreito()
    local tela = app("settings", { settings_tab = "web" })

    -- quem está visível: o menu vertical e a barra de abas (`display: none`
    -- do @media chega no nó como `hidden`)
    local function arranjo()
        local nav = tela:find_all({ class = "settings__nav" })[1]
        local abas = tela:find_all({ class = "settings__tabs" })[1]
        return { not nav.hidden, not abas.hidden }
    end

    tela:set_viewport(1400, 820)
    rende(tela)
    assert_eq(arranjo(), { true, false }, "em 1400px espera o menu vertical")

    tela:set_viewport(980, 820)
    rende(tela)
    assert_eq(arranjo(), { false, true }, "em 980px espera as abas")
    assert_eq(#tela:find_all({ class = "tabs__tab--active" }), 1)
    tela:vm("HomeSettings"):call("settings_tab_pick", "git")
    assert_eq(tela:get("settings_tab"), "git")
end

--- Git: provedor OAuth e token
function test_configuracoes_git()
    local tela = app("settings", { gitea_count = 1, settings_tab = "git" })
    for _, modo in { "oauth", "pat" } do
        tela:vm("SettingsGitTab"):set("mode", modo)
        rende(tela)
    end
end

--- Web Server
function test_configuracoes_web()
    local tela = app("settings", {
        settings_tab = "web",
        server_settings_public_base = "https://rustploy.meusite.com",
    })
    rende(tela)
    local textos = tela:texts()
    assert_true(
        tem_trecho(textos, "https://rustploy.meusite.com"),
        "URL pública ausente"
    )
    -- a ajuda vem do `field(description = …)`, logo abaixo do campo
    assert_true(
        tem_trecho(textos, "TLS certificates issued automatically"),
        "ajuda do e-mail ausente"
    )
    assert_true(
        tem_trecho(textos, "Derived from [api] domain/port"),
        "ajuda da URL ausente"
    )
end

--- Backups, chave de recuperação e recuperar: cada uma sobe, nos estados que
--- trocam o painel (chave já configurada, recém-gerada, recuperação em curso)
function test_configuracoes_backups_chave_e_recuperar()
    local tela = app("settings", {
        settings_tab = "backups",
    })
    rende(tela)
    for _, gerada in { false, true } do
        seta(tela, {
            settings_tab = "recoverykey",
            recovery_key_configured = true,
            recovery_key_public = "age1exemplo",
            recovery_key_generated = gerada,
            recovery_key_private = "AGE-SECRET-KEY-1EXEMPLO",
        })
        rende(tela)
        assert_true(
            tem_trecho(tela:texts(), "age1exemplo"),
            "chave pública ausente"
        )
        -- antes de gerar, o formulário do arquivo de recuperação
        assert_eq(
            tem_trecho(tela:texts(), "RECOVERY FILE"),
            gerada == false,
            "formulário do arquivo"
        )
    end
    for _, quantos in { "0", "1" } do
        seta(tela, { settings_tab = "recover" })
        tela:render()
        local aba = tela:vm("SettingsRecoverTab")
        aba:set("services_count", tonumber(quantos))
        aba:set("phase", "ready")
        rende(tela)
        assert_eq(
            tem_trecho(tela:buttons(), "Load recovery file"),
            quantos == "0",
            "botão de carregar o arquivo"
        )
    end
end

--- Manutenção: limpeza do Docker em cada recorrência
function test_configuracoes_manutencao()
    local tela = app("settings", {
        settings_tab = "maintenance",
        weekdays = SEMANA,
        runtime_cleanup_form = json.encode({
            enabled = true,
            kind = "daily",
            hours = "6",
            time = "03:00",
            weekday = "0",
            containers = true,
            images = true,
            images_all = false,
            images_older_than_hours = "168",
            volumes = false,
            volumes_all = false,
            networks = true,
            build_cache = true,
            build_cache_older_than_hours = "168",
            warm_after = true,
        }),
        runtime_cleanup_next_run_label = "hoje às 03:00",
        runtime_cleanup_last_run_text = "12/07 03:00 · 3 removidos · 120 MB "
            .. "liberados",
        runtime_cleanup_running = false,
    })
    for _, tipo in { "interval", "daily", "weekly" } do
        tela:vm("SettingsMaintenanceTab"):set("kind", tipo)
        rende(tela)
    end
end

--- Sincronização com o git: desligada, ligada, pausada (divergência), commit
--- recusado, removidos no git e auditoria de valores em claro
function test_configuracoes_sincronizacao_git()
    local StateGit = require("presentation/state_git")
    local SHA = "da3da09aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    local tela =
        app("settings", { settings_tab = "gitsync", gitea_providers = "[]" })
    rende(tela) -- desligada, sem snapshot ainda

    -- ligada em modo sync, tudo certo
    seta(
        tela,
        StateGit.context({
            mode = "sync",
            git_available = true,
            recovery_configured = true,
            last_commit = {
                sha = SHA,
                at = "2026-11-02T06:28:44Z",
                subject = "Atualiza projeto E2E",
            },
            last_push_ok = true,
            last_push_at = "2026-11-02T06:28:50Z",
            last_fetch_at = "2026-11-02T06:29:00Z",
        }, {})
    )
    seta(tela, { state_git_form_mode = "sync" })
    rende(tela)

    -- pausada por divergência + commit recusado + removidos + auditoria
    seta(
        tela,
        StateGit.context({
            mode = "sync",
            git_available = false,
            recovery_configured = false,
            ahead = 1,
            behind = 1,
            paused_reason = "o histórico divergiu",
            incoming_rejected = {
                sha = SHA,
                reason = "traz 1 valor(es) em claro",
            },
            removed_in_git = {
                {
                    id = "serviço:svc_web",
                    kind = "serviço",
                    name = "web",
                    project = "E2E",
                    sha = SHA,
                    at = "2026-11-02T06:28:44Z",
                },
            },
        }, {
            {
                definite = false,
                allowed = false,
                project = "E2E",
                scope = "projeto",
                what = "env PASSWORD_MIN_LENGTH",
            },
            {
                definite = true,
                allowed = false,
                project = "E2E",
                scope = "serviço api",
                what = "token de webhook sem cifra",
            },
        })
    )
    rende(tela)
    -- Os painéis abaixo do formulário (situação, divergência, removidos) são
    -- irmãos dentro do scrollable: já sumiram em silêncio quando ficaram fora
    -- de uma coluna só.
    local textos = tela:texts()
    assert_true(
        tem_trecho(textos, "o histórico divergiu"),
        "painel de divergência ausente"
    )
    assert_true(tem_trecho(textos, "web"), "lista de removidos no git ausente")
    for _, modo in { "off", "commit", "sync" } do
        tela:set("state_git_form_mode", modo)
        rende(tela)
    end
end

--- Atualizações: sem consulta ainda, com versão nova e com erro do daemon
function test_configuracoes_atualizacoes()
    local tela = app("settings", { settings_tab = "updates" })
    rende(tela)

    seta(tela, {
        update_current_version = "0.1.7",
        update_latest_version = "0.1.8",
        update_checked_at_label = "25/10 14:03",
        update_is_available = true,
        update_release_url = "https://github.com/o/r/releases/tag/v0.1.8",
        update_message = "Há uma versão nova: 0.1.8",
    })
    rende(tela)

    seta(tela, {
        update_is_available = false,
        update_message = "UpdateCheckFailed: não consegui consultar o GitHub",
    })
    rende(tela)

    -- Com o helper de instalação: botões de atualizar e reverter, e o
    -- resultado da última tentativa (lido do daemon depois que a janela volta
    -- ao login).
    seta(tela, {
        update_is_helper_available = true,
        update_is_available = true,
        update_progress_message = "A atualização falhou: assinatura inválida",
    })
    rende(tela)
    seta(tela, { update_is_available = false, update_progress_message = "" })
    rende(tela)

    -- Atualização do app: sem consulta, com versão nova instalável (.deb +
    -- pkexec) e com versão nova num app que não veio de .deb (só o comando
    -- manual).
    seta(tela, {
        update_app_current_version = "0.1.21",
        update_app_latest_version = "0.1.21",
        update_app_message = "O app está na versão mais recente.",
    })
    rende(tela)
    seta(tela, {
        update_app_latest_version = "0.1.22",
        update_app_is_available = true,
        update_app_can_update = true,
        update_app_message = "Há uma versão nova do app: 0.1.22",
    })
    rende(tela)
    -- Windows (zip do install.ps1): a mesma tela, com o texto da troca de
    -- arquivos.
    seta(tela, {
        update_app_install_kind = "zip",
        update_app_apply_hint = "O app baixa a versão nova e confere a "
            .. "assinatura; depois fecha, troca os arquivos e reabre sozinho.",
    })
    rende(tela)
    seta(tela, {
        update_app_can_update = false,
        update_app_manual_command = "irm https://raw.githubusercontent.com/"
            .. "antoniofernandodj/rustploy/main/install.ps1 | iex",
    })
    rende(tela)
end

-- ── serviço ─────────────────────────────────────────────────────────────────

local function servico(aba)
    return app("service", {
        tab = aba or "general",
        env_text_open = true,
        service_env = {
            { key = "__c0", value = "# comentário", kind = "comment" },
            {
                key = "OLA",
                key_display = "OLA",
                value = "mundo",
                kind = "plain",
            },
            {
                key = "A_VERY_LONG_ENVIRONMENT_VARIABLE_NAME_"
                    .. "THAT_SHOULD_BE_TRUNCATED",
                key_display = "A_VERY_LONG_ENVIRONMENT_VARIABLE_NAME_TH…",
                value = "x",
                kind = "plain",
            },
        },
        deployment_selected = "abc123",
        service_webhook_supported = true,
        service_webhook_url = "https://rustploy.meusite.com/webhook/"
            .. "svc_01ABC/f4b53d4d9d574a55",
        service_webhook_url_short = "https://rustploy.meusite.com/webhook/"
            .. "svc_01ABC…",
        gitea_count = 1,
        provider_tab = "gitea",
    })
end

--- cada aba da tela de serviço avalia
function test_servico_cada_aba()
    each({
        { "general" },
        { "connection" },
        { "environment" },
        { "domains" },
        { "deployments" },
        { "healthcheck" },
        { "logs" },
        { "advanced" },
    }, function(aba)
        rende(servico(aba))
    end)
end

--- aba Domains: portas TCP (lista, sugestões clicáveis e botões) e o estado
--- vazio
function test_servico_domains_portas_tcp()
    local Format = require("presentation/format")
    local tela = servico("domains")
    local spec = {
        port = 9000,
        tcp_ports = {
            { host_port = 20002 },
            { host_port = 20003, container_port = 9001, label = "console" },
        },
    }
    seta(tela, {
        service_spec = spec,
        service_port_suggestions = Format.port_suggestions_json({
            {
                port = 15692,
                label = "métricas",
                sources = { "listening" },
                internal = false,
            },
        }),
        service_port_suggestions_count = 1,
    })
    local textos = tela:texts()
    assert_true(
        tem_trecho(textos, "HOST TCP PORTS (2)"),
        "título da lista ausente"
    )
    assert_true(tem_trecho(textos, "20003"), "porta do host ausente")
    assert_true(tem_trecho(textos, "→ 9001"), "porta do container ausente")
    assert_true(tem_trecho(textos, "console"), "rótulo ausente")
    local botoes = tela:buttons()
    assert_true(
        tem_trecho(botoes, "Suggest container ports"),
        "botão de sugerir ausente"
    )
    assert_true(
        tem_trecho(botoes, "15692 metrics (listening now)"),
        "sugestão clicável ausente"
    )
    assert_true(tem_trecho(botoes, "Add port"), "botão de adicionar ausente")
    -- sem portas: o estado vazio aparece
    seta(tela, { service_spec = { port = 9000, tcp_ports = {} } })
    assert_true(
        tem_trecho(tela:texts(), "No TCP port configured."),
        "estado vazio ausente"
    )
end

--- aba Environment: secrets do serviço aparecem (nome editável no lugar), com
--- o botão "→ secret" nas variáveis em claro
function test_servico_environment_secrets_do_servico()
    local tela = servico("environment")
    tela:eval([[
        local format = require("presentation/format")
        require("infra/screen_stores").environment.set {
            service_secrets = format.secret_rows({ "POSTGRES_PASSWORD", "API_TOKEN" }),
            service_secrets_count = 2,
        }
    ]])
    rende(tela)
    -- o nome é um campo sem borda (renomeia sozinho), sem botão ✏️
    local nomes =
        tela:find_all({ kind = "textinput", class = "env__inline-name" })
    assert_eq(#nomes, 2)
    assert_false(
        tem_trecho(tela:buttons(), "✏️"),
        "o botão de renomear voltou"
    )
    assert_true(
        tem_trecho(tela:buttons(), "🔒"),
        "botão de mover para secret ausente"
    )
    assert_true(
        tem_trecho(tela:buttons(), "↑"),
        "botão de subir para o projeto ausente"
    )
    assert_true(
        tem_trecho(tela:buttons(), "🔓"),
        "botão de voltar a variável ausente"
    )
    -- sem secrets: o estado vazio aparece
    seta(tela, { service_secrets = "[]", service_secrets_count = 0 })
    assert_true(
        tem_trecho(tela:texts(), "No secret in this service yet."),
        "estado vazio ausente"
    )
end

--- aba Advanced: dependências (lista, seletor e botão) e a caixa de religar no
--- boot
function test_servico_advanced_dependencias()
    local State = require("infra/state")
    local tela = servico("advanced")
    -- os candidatos saem do snapshot (o ViewModel da aba os lê de
    -- State.last_pairs)
    State.last_pairs = {
        { svc = { id = "svc_db", spec = { name = "db", project_id = "p1" } } },
        {
            svc = {
                id = "svc_cache",
                spec = { name = "cache", project_id = "p1" },
            },
        },
        {
            svc = {
                id = "svc_api",
                spec = { name = "api", project_id = "p1" },
            },
        },
    }
    seta(tela, {
        selected_service = "svc_api",
        service_spec = { project_id = "p1", depends_on = { "svc_db" } },
    })
    tela:render()
    local textos = tela:texts()
    assert_true(tem_trecho(textos, "db"), "dependência atual ausente")
    assert_true(
        tem_trecho(tela:buttons(), "Add dependency"),
        "botão de adicionar dependência ausente"
    )
    -- sem dependências: o estado vazio aparece
    seta(tela, { service_spec = { project_id = "p1", depends_on = {} } })
    tela:render()
    assert_true(
        tem_trecho(tela:texts(), "No dependencies."),
        "estado vazio ausente"
    )
    State.last_pairs = {}
end

--- o formatter: o próprio serviço e as dependências já postas não entram como
--- candidatos
function test_dependencias_candidatos_e_removido()
    local Format = require("presentation/format")
    local servicos = {
        { id = "a", spec = { name = "a" } },
        { id = "b", spec = { name = "b" } },
        { id = "c", spec = { name = "c" } },
    }
    local candidatos = json.decode(
        Format.dependency_options({ depends_on = { "b" } }, "a", servicos)
    )
    assert_eq(#candidatos, 1)
    assert_eq(candidatos[1].id, "c")
    -- id que sumiu aparece com rótulo próprio, para dar para remover
    local linhas = json.decode(
        Format.dependency_rows({ depends_on = { "fantasma" } }, servicos)
    )
    assert_true(string.find(linhas[1].name, "fantasma", 1, true) ~= nil)
end

--- aba Geral: origem Git, zip e compose
function test_servico_geral_por_origem()
    local tela = servico("general")
    seta(
        tela,
        { service_source_kind = "Git", error_service_form_general_port = "" }
    )
    for _, provedor in { "git", "zip" } do
        tela:set("provider_tab", provedor)
        rende(tela)
    end
    seta(tela, {
        service_source_kind = "Compose",
        service_compose_original = "services:\n  web:\n    image: nginx\n",
    })
    rende(tela)
end

--- aba Deployments: webhook sem token e em serviço compose
function test_servico_webhook()
    local tela = servico("deployments")
    tela:set("service_webhook_url", "")
    rende(tela)
    tela:set("service_webhook_supported", false)
    rende(tela)
end

-- ── a estrutura que a tela mostra ───────────────────────────────────────────

--- só a tela ativa é avaliada: o login não vaza para dentro do shell
function test_so_a_tela_ativa_e_avaliada()
    local login = app()
    local shell = app("deployments")
    assert_ne(login:texts(), shell:texts())
end

--- as grades de cards (projetos e serviços) passam o item inteiro (`spread`)
function test_grades_de_cards_com_spread()
    local campos = {
        "id",
        "name",
        "description",
        "service_count",
        "running_count",
        "can_delete",
        "port",
        "status_label",
        "status_color",
        "cpu",
        "mem",
        "container_name",
        "container_id",
        "container_extra",
        "project",
        "warm_label",
        "warm_color",
        "warm_reason",
        "container_name_full",
        "container_id_full",
    }
    -- O card de preenchimento: todas as props que o componente exige, vazias.
    local function filler()
        local card = { filler = true, has_warm = false }
        for _, campo in campos do
            card[campo] = ""
        end
        return card
    end

    local tela = app("projects", { data_loading = false })
    tela:set("project_rows", {
        {
            cards = {
                {
                    filler = false,
                    id = "prj_1",
                    name = "acme",
                    description = "loja",
                    service_count = "3",
                    running_count = 2,
                    can_delete = false,
                },
                filler(),
            },
        },
    })
    rende(tela)
    assert_true(
        tem_trecho(tela:texts(), "acme"),
        "o card do projeto não foi renderizado"
    )

    seta(tela, {
        view = "project_services",
        project_tab = "services",
        project_loading = false,
        project_services = {
            {
                cards = {
                    {
                        filler = false,
                        id = "svc_1",
                        name = "api",
                        project = "acme",
                        port = "8080",
                        status_label = "Rodando",
                        status_color = "#A6E3A1",
                        cpu = "1.2%",
                        mem = "64 MB",
                        container_name = "acme-api",
                        container_id = "abc123",
                        container_extra = "+1",
                        has_warm = false,
                        warm_label = "",
                        warm_color = "",
                        warm_reason = "",
                        container_name_full = "",
                        container_id_full = "",
                    },
                    filler(),
                },
            },
        },
    })
    rende(tela)
    assert_true(
        tem_trecho(tela:texts(), "api"),
        "o card do serviço não foi renderizado"
    )
end

--- a tela Em execução: o each aninhado (projeto -> serviços) chega aos cards
function test_em_execucao_cards_aninhados()
    local tela = app("running", {
        running_count = 1,
        running = {
            {
                project_id = "prj_1",
                project_name = "loja",
                count_label = "1 serviço",
                rows = {
                    {
                        cards = {
                            {
                                filler = false,
                                id = "svc_1",
                                name = "api",
                                port = "8080",
                                status_label = "rodando",
                                status_color = "#3FB950",
                                kind_label = "App · Git",
                                branch = "main",
                                detail = "https://example.com/r.git",
                                domains = "domínio: app.example.com",
                                cpu = "1.0%",
                                mem = "10 MB",
                                checks = "1. migrate",
                                has_webhook = true,
                                webhook = "https://h/webhook/svc_1/tok",
                                webhook_shown = "https://h/webhook/svc_1/"
                                    .. "••••••••",
                                reveal_label = "Mostrar",
                                has_warm = true,
                                warm_label = "frio",
                                warm_color = "muted",
                            },
                        },
                    },
                },
            },
        },
    })
    assert_has_text(tela, "loja")
    assert_has_text(tela, "api")
    assert_true(
        tem_trecho(tela:texts(), "••••••••"),
        "webhook mascarado"
    )
    assert_true(tem_trecho(tela:buttons(), "Deploy"), "atalho de deploy")
end

-- ── navegação e estilo resolvido ────────────────────────────────────────────

local function nav_projects(tela)
    for _, b in tela:find_all({ kind = "button" }) do
        if tostring(b.attrs.on_click):find("^Shell@@%x+::nav_projects$") then
            return b
        end
    end
    return nil
end

--- o item Projects da sidebar fica aceso nas sub-telas (não só em "projects")
-- Foi um bug real: o nav_item comparava `{view}` com UMA view só, e
-- `project_services`/`service` não são "projects".
function test_nav_projects_fica_aceso_nas_subtelas()
    each({
        { "deployments", false },
        { "projects", true },
        { "project_services", true },
        { "service", true },
        { "settings", false },
    }, function(visao, aceso)
        local item = nav_projects(app(visao))
        assert_not_nil(item, "o item Projects deveria existir na sidebar")
        assert_eq(item.style.color == "#1F6FEB", aceso, "view=" .. visao)
    end)
end

--- Settings mostra um ponto quando há versão nova do daemon, e só então
function test_nav_settings_mostra_ponto_com_versao_nova()
    local function pontos(tela)
        local total = 0
        for _, t in tela:texts() do
            if t == "●" then
                total += 1
            end
        end
        return total
    end
    local tela = app("projects", { update_is_available = false })
    local antes = pontos(tela)
    tela:set("update_is_available", true)
    assert_eq(pontos(tela), antes + 1, "versão nova acende um ponto a mais")
end

--- o item aceso recolore ícone e rótulo pelo combinador `.nav-item--active >
--- …`
-- Se a regra composta não casasse, o item aceso ficaria com as cores base
-- (`--faint`/`--muted`), sem erro algum.
function test_nav_item_aceso_recolore_os_filhos_pelo_combinador()
    each({
        { "projects", "#E6EDF3", "#E6EDF3" },
        { "deployments", "#6E7681", "#8B949E" },
    }, function(visao, icone, rotulo)
        local item = nav_projects(app(visao))
        assert_not_nil(item, "o item Projects deveria existir na sidebar")
        local cores = {}
        for _, filho in item.children do
            table.insert(cores, filho.style.color)
        end
        assert_eq(cores, { icone, rotulo }, "view=" .. visao)
    end)
end

--- a sidebar é uma <drawer> ligada à chave `menu`
function test_sidebar_e_uma_gaveta_ligada_a_chave_menu()
    local tela = app("deployments", { menu = true })
    tela:set_viewport(731, 680)

    local gatilhos = 0
    for _, b in tela:find_all({ kind = "button" }) do
        if b.attrs.on_click == "drawer::toggle:store.shell.menu" then
            gatilhos += 1
        end
    end
    assert_eq(
        gatilhos,
        1,
        'esperava um botão on_click="drawer::toggle:store.shell.menu" (o ☰ da '
            .. "topbar)"
    )

    -- Gaveta aberta: os rótulos aparecem. `texts()` só devolve os visíveis,
    -- então um rótulo forçado a `hidden` não passaria aqui.
    local rotulos = {}
    for _, t in tela:texts() do
        if
            t == "Deploy Engine"
            or string.find(t, "Projects (", 1, true) == 1
        then
            table.insert(rotulos, t)
        end
    end
    assert_eq(
        #rotulos,
        2,
        'esperava "Deploy Engine" e "Projects (N)" na gaveta aberta'
    )
end

-- Em `view = "service"`, as ações têm duas fileiras que se alternam por
-- largura.
-- Desde a 0.1.69, Deploy/Reload/Rebuild/Warm/Exportar moram num
-- `dropdownbutton` (um `menu` do motor, não um `button`); só o Stop segue
-- botão, à parte.
local ACOES_TEXTO = { "Stop" }
local ACOES_ICONE = { "■" }

--- aba Logs: a lista "Execuções anteriores" só aparece com execuções, e cada
--- linha tem Ver logs / Excluir
function test_servico_aba_logs_lista_execucoes_anteriores()
    local SD = require("presentation/service_detail")
    local tela = servico("logs")
    tela:render()
    local logs = tela:vm("ServiceLogsTab")
    -- sem execuções passadas: só o botão dos "Logs de execução"
    seta(logs, { executions_visible = false, executions = json.array({}) })
    assert_has_button(tela, "Execution logs")
    assert_no_button(tela, "View logs")
    seta(logs, {
        executions_visible = true,
        selected_none = true,
        selected_label = "Clear selected (0)",
        executions = json.array(SD.log_execution_rows({
            {
                container_ids = { "old000000002" },
                deployment_id = "dep_2",
                started_at = "2026-11-05T10:00:00Z",
                ended_at = "2026-11-05T11:00:00Z",
                lines = 20,
                bytes = 2048,
                outcome = "Stopped",
            },
        }, {})),
    })
    assert_has_button(tela, "View logs")
    assert_has_button(tela, "Delete")
    assert_has_button(tela, "Select all")
    assert_true(
        tem_trecho(tela:texts(), "dep_2"),
        "resumo da execução ausente"
    )
    -- sem seleção o "Limpar selecionados" fica travado
    local travado = tela:find_all({ text = "Clear selected (0)" })
    assert_eq(#travado, 1)
    assert_eq(travado[1].attrs.disabled, true)
    seta(logs, {
        selected_none = false,
        selected_label = "Clear selected (1)",
    })
    local livre = tela:find_all({ text = "Clear selected (1)" })
    assert_eq(#livre, 1)
    -- Sem `disabled` à mão (o ocupado é do motor): livre = atributo ausente ou
    -- false.
    assert(
        livre[1].attrs.disabled ~= true,
        "com seleção o botão fica livre"
    )
end

--- as ações do serviço viram ícones quando a janela estreita
function test_acoes_do_servico_viram_icones_quando_estreito()
    local tela = app("service", { tab = "general" })

    tela:set_viewport(1400, 820)
    assert_eq({
        contagem(tela:buttons(), ACOES_TEXTO),
        contagem(tela:buttons(), ACOES_ICONE),
    }, { 1, 0 }, "em 1400px espera o Stop de texto e nenhum ícone")

    tela:set_viewport(980, 820)
    assert_eq({
        contagem(tela:buttons(), ACOES_TEXTO),
        contagem(tela:buttons(), ACOES_ICONE),
    }, { 0, 1 }, "em 980px espera o Stop em ícone e nenhum de texto")

    -- as duas fileiras (compacta e completa) têm o seu split button de Deploy
    assert_eq(
        #tela:find_all({ kind = "menu" }),
        2,
        "um dropdownbutton por fileira"
    )
end

-- ── trava de ação em andamento ──────────────────────────────────────────────

-- (A trava de ação em andamento — `app(busy_buttons = true)` — passou a ser
-- por instância e comando; o teste dela mora no glacier-ui, não dá para
-- disparar a ação suspensa daqui por `tela:call`.)

--- projeto: o ↓ de mover só destrava com um serviço de destino escolhido (a
--- opção nula "escolha…" o trava)
function test_projeto_mover_so_destrava_com_destino()
    local tela = projeto()
    seta(tela, {
        project_tab = "env",
        project_service_options = '[{"id":"","display":"escolha"},'
            .. '{"id":"svc1","display":"db"}]',
        project_env = {
            {
                key = "A",
                key_display = "A",
                value = "x",
                kind = "plain",
                secret_name = "",
            },
        },
        has_move_target = false,
    })
    local travado = tela:find_all({ text = "↓" })
    assert_eq(#travado, 1)
    assert_eq(travado[1].attrs.disabled, true)
    tela:set("has_move_target", true)
    local livre = tela:find_all({ text = "↓" })
    assert_eq(#livre, 1)
    assert(livre[1].attrs.disabled ~= true, "com destino o ↓ fica livre")
end

-- ── variáveis e secrets de um job ───────────────────────────────────────────

--- a tela do job avalia e mostra envs, secrets e os mesmos botões do serviço
function test_job_env_tela()
    local Format = require("presentation/format")
    local tela = app("job", {
        job_tab = "env",
        job_name = "backup",
        job_detail = grade_um(JOB_PARADO),
        job_env_name = "backup",
        job_env = Format.env_json_with_comments({
            { key = "OLA", value = { Plain = "mundo" } },
            { key = "TOKEN", value = { Secret = "TOKEN" } },
        }, {}),
        job_env_count = 2,
        job_secrets = Format.secret_rows({ "TOKEN" }, "job:job_1"),
        job_secrets_count = 1,
    })
    tela:set("job_env_job_id", "job_1")
    tela:eval([[
        local EnvRows = require("handlers/projects/env_rows")
        EnvRows.publish(
            "job",
            require("infra/screen_stores").job_env_panel.job_env
        )
        EnvRows.set_secret_options(
            "job",
            { { name = "TOKEN", label = "TOKEN" } }
        )
    ]])
    rende(tela)
    local textos = tela:texts()
    assert_eq(tela:get("job_name"), "backup")
    for _, botao in { "🔒", "↑", "🔓", "👁" } do
        assert_true(
            tem_trecho(tela:buttons(), botao),
            "botão " .. botao .. " ausente"
        )
    end
    -- o nome do secret é um campo sem borda (renomeia sozinho, como o nome do
    -- projeto): sem ✏️
    assert_false(
        tem_trecho(tela:buttons(), "✏️"),
        "o botão de renomear voltou"
    )
    local nomes =
        tela:find_all({ kind = "textinput", class = "env__inline-name" })
    assert_eq(#nomes, 1)
    -- linha editável no lugar: chave e valor sem borda, "usar secret" com
    -- lista, OK só depois de mexer
    local chaves =
        tela:find_all({ kind = "textinput", class = "env__inline-key" })
    assert_eq(#chaves, 2)
    assert_eq(tela:get(chaves[1].attrs.value_var), "OLA")
    local valores =
        tela:find_all({ kind = "textinput", class = "env__inline" })
    assert_eq(
        #valores,
        1,
        "a variável secret mostra a lista, não o campo do valor"
    )
    assert_eq(tela:vm("EnvRow", 1):get("value"), "mundo")
    assert_eq(#tela:find_all({ class = "env__secret-select" }), 1)
    assert_eq(
        #tela:find_all({ kind = "checkbox", class = "env__use-secret" }),
        3,
        "2 linhas + o form de adicionar"
    )
    assert_false(
        tem_trecho(tela:buttons(), "OK"),
        "sem alteração não há OK"
    )
    tela:vm("EnvRow", 1):set("value", "terra")
    rende(tela)
    assert_true(tem_trecho(tela:buttons(), "OK"), "depois de mexer falta o OK")
    assert_eq(tela:vm("EnvRow", 1):get("value"), "terra")
    -- sem secrets: o estado vazio aparece
    seta(tela, { job_secrets = "[]", job_secrets_count = 0 })
    assert_true(
        tem_trecho(tela:texts(), "No secret in this job yet."),
        "estado vazio ausente"
    )
    -- editor .env aberto
    seta(tela, { job_env_text_open = true, job_env_text = "A=1" })
    rende(tela)
end

-- ── banco compartilhado nas duas pontas ─────────────────────────────────────
-- docs/plano-banco-compartilhado-nas-duas-pontas.md no agregador.

--- o lado de quem usa fica na tela do PROJETO (o database é do projeto)
function test_databases_aba_do_projeto()
    local tela = projeto()
    seta(tela, {
        project_tab = "databases",
        project_databases = '[{"id":"mdb_1","name":"rdo_itemize",'
            .. '"server":"pg-central · infra","env_var":"URL_BANCO_DADOS",'
            .. '"url":"postgresql://x","limit":"","timeout":""}]',
        project_databases_count = 1,
        project_shared_servers = '[{"id":"svc_pg","name":"pg-central · '
            .. 'infra"}]',
        project_shared_servers_count = 1,
    })
    rende(tela)
    local textos = tela:texts()
    assert_eq(
        #tela:find_all({ text = "Shared databases (1)" }),
        1,
        "a aba no projeto, com a contagem"
    )
    assert_true(
        tem_trecho(textos, "SHARED DATABASES OF THIS PROJECT (1)"),
        "título da aba"
    )
    assert_true(
        tem_trecho(textos, "← pg-central · infra"),
        "o servidor de origem aparece"
    )
    assert_eq(#tela:find_all({ text = "Use shared database" }), 1)
    assert_eq(#tela:find_all({ text = "Edit" }), 1, "um Editar por database")

    assert_false(tem_trecho(tela:texts(), "EDIT DATABASE"))
    tela:vm("ProjectDatabasesTab"):call("edit", "mdb_1")
    rende(tela)
    assert_true(tem_trecho(tela:texts(), "EDIT DATABASE rdo_itemize"))
    assert_eq(#tela:find_all({ text = "Save" }), 1)

    -- sem servidor compartilhado: o aviso no lugar do formulário
    seta(
        tela,
        { project_shared_servers = "[]", project_shared_servers_count = 0 }
    )
    rende(tela)
    assert_eq(#tela:find_all({ text = "Use shared database" }), 0)
    assert_true(tem_trecho(tela:texts(), "There is no shared database server"))
end

--- num serviço comum, a aba Databases não aparece mais
function test_databases_sem_aba_no_servico_comum()
    local tela =
        app("service", { tab = "general", service_databases_tab = false })
    rende(tela)
    assert_eq(#tela:find_all({ text = "Databases" }), 0)
end

--- no servidor compartilhado, cada database ganha Editar e o "usar" some
function test_databases_lado_do_servidor()
    local tela = app("service", {
        tab = "databases",
        service_shared = true,
        service_databases_tab = true,
        service_shared_databases = '[{"id":"mdb_1","name":"gestao",'
            .. '"project":"gestão","env_var":"DATABASE_URL",'
            .. '"url":"postgresql://x","limit":"","timeout":""}]',
        service_shared_databases_count = 1,
        shared_database_edit_id = "",
    })
    rende(tela)
    assert_true(tem_trecho(tela:texts(), "→ gestão"))
    assert_eq(#tela:find_all({ text = "Edit" }), 1)
    assert_eq(#tela:find_all({ text = "Use shared database" }), 0)
    assert_false(tem_trecho(tela:texts(), "SHARED DATABASES OF THIS PROJECT"))
end

--- contador ainda carregando não afirma vazio; o editor segue o booleano
function test_ingress_rotas_proprias__contador_e_editor_tipados()
    local tela =
        app("ingress", { ingress_tab = "custom", custom_routes_count = "…" })
    assert_not_nil(tela:render())
    assert_false(tem_trecho(tela:texts(), "No custom route"))
    tela:set("custom_routes_count", 0)
    assert_not_nil(tela:render())
    assert_true(tem_trecho(tela:texts(), "No custom route"))
    assert_false(tem_trecho(tela:buttons(), "Close"))
    seta(
        tela,
        { route_editor_open = true, route_editor_title = "Editor de rota" }
    )
    assert_not_nil(tela:render())
    assert_true(tem_trecho(tela:texts(), "Editor de rota"))
    assert_true(tem_trecho(tela:buttons(), "Close"))
end
