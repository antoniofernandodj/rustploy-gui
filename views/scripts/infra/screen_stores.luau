--!strict
-- infra/screen_stores.luau — o estado que stream e handlers gravam e as telas
-- leem, agrupado por quem lê (`app_store` do glacier-ui). Cada ViewModel
-- declara os seus em `store = ...`; quem grava importa este módulo como
-- `Stores` e grava só pelo método:
--
--     Stores.login.set { status_line = "…", busy = true }  -- vários campos
--     Stores.login.set("status_line", talvez_nil)  -- um; nil = padrão
--     Stores.login.reset()  -- tudo de volta ao padrão
--
-- `Stores.x.campo = v` é erro (glacier-ui 0.184). Na forma de tabela um valor
-- nil some e não grava nada: quando o valor pode ser nil, use set("campo", v).
-- O módulo volta congelado: `Stores.x = v` trocaria o store sem gravar nada.

local M = {}

M.access = app_store("access", {
    infra_access_is_bucket = "",
    infra_access_rows = json.array({}),
})

M.add_env_form_shared = app_store("add_env_form_shared", {
    project_secrets = json.array({}),
})

M.adopt_volume = app_store("adopt_volume", {
    volumes_adopt_service_options = "",
    volumes_adopt_title = "",
})

M.advanced = app_store("advanced", {
    service_warm_choice_locked = true,
    service_warm_after_cleanup = false,
    service_warm_choice_locked_reason = "",
    service_warm_choice_present = false,
})

M.advanced_shared = app_store("advanced_shared", {
    service_source_kind = "",
})

M.advanced_shared_2 = app_store("advanced_shared_2", {
    service_action_message = "",
})

M.app_form_shared = app_store("app_form_shared", {
    error_new_service_name = "",
})

M.backup_policy = app_store("backup_policy", {
    data_backup_next = "",
})

M.connection = app_store("connection", {
    service_can_share = false,
})

M.connection_shared = app_store("connection_shared", {
    service_shared = false,
})

M.containers_shared = app_store("containers_shared", {
    runtime_message = "",
})

M.dados = app_store("dados", {
    data_backup_enabled = false,
    data_backup_stop = true,
    data_backup_blocked = "",
    data_backup_checks = "",
    data_backup_hours = "6",
    data_backup_keep = "7",
    data_backup_kind = "daily",
    data_backup_list_error = "",
    data_backup_ready = false,
    data_backup_run_label = "",
    data_backup_running = false,
    data_backup_session = "",
    data_backup_time = "03:00",
    data_backup_weekday = "0",
    data_backups = json.array {},
    data_backups_count = 0,
    data_blocked = "",
    data_can_export = false,
    data_encrypt = false,
    data_export_session = "",
    data_file_name = "",
    data_message = "",
    data_notes_text = "",
    data_parts_text = "",
    data_preview_text = "",
    data_result_text = "",
    service_volume_count = "",
    service_volume_rows = json.array({}),
    service_volumes_supported = "",
})

-- Estado transitório da barra de tarefas do desktop.
M.desktop = app_store("desktop", {
    -- Os atalhos e os widgets da grade (handlers/shell/desktop_layout.luau).
    desktop_items = json.array({}),
    desktop_sort_mode = "free",
    desktop_next_job = "—",
    desktop_last_backup = "",
    desktop_server_clock = "--:--",
    desktop_notifications = json.array({}),
    desktop_unread_count = 0,
    desktop_notification_total = 0,
    desktop_widget_server = true,
    desktop_widget_deploys = true,
    -- A chave do popover do botão Iniciar: "true" com o menu aberto, ""
    -- fechado. O `open()` do desktop.vm a limpa para o menu fechar ao abrir
    -- uma janela.
    desktop_start_menu = "",
    -- Os aplicativos do menu e a busca dele (handlers/shell/start_menu.luau).
    desktop_apps = json.array({}),
    desktop_system_apps = json.array({}),
    desktop_search = "",
    desktop_search_results = json.array({}),
    desktop_search_is_empty = false,
    -- Janelas de mini-app abertas, para as pills da barra de tarefas:
    -- [{ id, title, view, icon }] (JSON). O `open()` acrescenta; a janela
    -- avisa o fechamento por `broadcast("mini_app_closed")`.
    desktop_windows = json.array({}),
    desktop_window_seq = "0",
})

M.desktop_window = app_store("desktop_window", {
    desktop_window_target = "",
    desktop_window_view = "running",
    desktop_window_title = "Rustploy",
    desktop_window_id = "",
    -- As preferências da área de trabalho na hora da abertura (JSON).
    desktop_window_layout = "",
})

M.database_form = app_store("database_form", {
    new_service_database_has_dbname = false,
    new_service_database_has_password = false,
    new_service_database_has_replica = false,
    new_service_database_has_rootpw = false,
    new_service_database_has_user = false,
    new_service_database_label = "",
    new_service_image = "",
})

M.databases = app_store("databases", {
    service_shared_databases = "",
    shared_database_url = "",
    shared_database_url_short = "",
    service_shared_databases_count = "",
    shared_database_edit_env = "",
    shared_database_edit_id = "",
    shared_database_edit_limit = "",
    shared_database_edit_timeout = "",
})

M.deploy_engine_shared = app_store("deploy_engine_shared", {
    deploy_engine_queued_count = "",
})

M.deploy_engine_shared_2 = app_store("deploy_engine_shared_2", {
    deploy_engine_recent_count = "…",
})

-- O mapa de dependências. `dependencies_rev` muda quando outra janela mexe no
-- servidor: a tela busca o grafo de novo e mantém a escolha.
M.dependencies = app_store("dependencies", {
    dependencies_rev = 0,
    dependencies_selected = "",
    dependencies_display = "flat",
    dependencies_service = "",
})

-- O diálogo do plano de deploy (handlers/services/deploy_plan.luau).
M.deploy_plan = app_store("deploy_plan", {
    deploy_plan_rows = json.array({}),
})

M.deployments = app_store("deployments", {
    release_diff_can_rollback = "",
    release_diff_groups = json.array({}),
    release_diff_is_empty = "",
    release_diff_open = false,
    release_diff_release_id = "",
    release_diff_title = "",
    service_deployments = json.array({}),
    service_deployments_count = "",
    service_webhook_supported = "",
    service_webhook_url = "",
})

M.deployments_2 = app_store("deployments_2", {
    deployments = json.array({}),
    deployments_message = "",
})

M.destroy_environment = app_store("destroy_environment", {
    environment_destroy_hint = "",
    environment_destroy_title = "",
})

M.edit_shared_database = app_store("edit_shared_database", {
    shared_database_edit_name = "",
})

-- Os secrets que o "usar secret" de uma variável oferece, por escopo
-- (handlers/projects/env_rows.luau).
M.env_secret_options = app_store("env_secret_options", {
    project_env_secret_options = json.array({}),
    service_env_secret_options = json.array({}),
    job_env_secret_options = json.array({}),
})

M.environment = app_store("environment", {
    service_env = json.array({}),
    env_text_open = false,
    service_secrets = json.array({}),
    service_secrets_count = "",
})

M.executando = app_store("executando", {
    deploy_engine_detail_rows = "",
    deploy_engine_active = json.array({}),
    deploy_engine_detail_open = false,
    deploy_engine_detail_steps = json.array({}),
    deploy_engine_detail_title = "",
})

M.executando_shared = app_store("executando_shared", {
    data_loading = true,
})

M.export_actions = app_store("export_actions", {
    export_error = "",
    export_message = "",
})

M.fila = app_store("fila", {
    deploy_engine_paused = false,
    deploy_engine_queued = json.array({}),
})

-- O Explorador (shell/explorer, handlers/shell/explorer.luau): a árvore no
-- formato do `treeview`, o caminho escolhido, os caminhos abertos e a lista da
-- pasta mostrada à direita.
M.explorer = app_store("explorer", {
    -- As abas abertas: `{ id, title, icon, active }` (explorer_tabs.luau).
    explorer_tabs = json.array({}),
    -- O que o painel mostra: folder | service | job.
    explorer_content = "folder",
    -- A árvore desenhada: os nós visíveis, achatados (Tree.flat).
    explorer_nodes = json.array({}),
    -- Onde a aba está (o caminho da pasta, do serviço ou do job).
    explorer_selected = "",
    -- O item a mostrar quando os dados chegarem (`tipo|id|aba`), semeado por
    -- quem abre a janela.
    explorer_target = "",
    explorer_open = "",
    explorer_sizes = "300 fill",
    explorer_rows = json.array({}),
    -- O menu de botão direito com mais de um item escolhido: as ações que
    -- valem para todos e se o grupo é misto (explorer_group.luau).
    explorer_group_actions = json.array({}),
    explorer_group_is_mixed = false,
    -- A pasta aberta, quando ela aceita um item da Infra solto nela.
    explorer_drop_target = "",
    explorer_drop_accepts = "nothing",
    -- A célula da grade, na vista de ícones e na de ícones grandes.
    explorer_cell_width = 156,
    explorer_cell_height = 168,
    -- O item escolhido na pasta; com mais de um, `explorer_selection`.
    explorer_row = "",
    explorer_selection = json.array({}),
    explorer_title = "",
    explorer_hint = "",
    -- O projeto de outro servidor aberto na pasta Rede ("" nas demais).
    -- Propriedades de um projeto ou serviço de outro servidor e o assistente
    -- "Importar de outro servidor" (handlers/shell/explorer_remote.luau).
    explorer_remote_properties = "",
    explorer_remote_name = "",
    explorer_remote_kind = "",
    explorer_remote_tab = "general",
    explorer_remote_summary = json.array({}),
    explorer_remote_vars = json.array({}),
    explorer_remote_secrets = json.array({}),
    explorer_remote_vars_empty = true,
    explorer_remote_secrets_empty = true,
    explorer_import = false,
    explorer_import_session = 0,
    explorer_import_seed = "",
    -- A barra de endereço: o crachá (`explorer_crumb`) vira campo ao clicar.
    explorer_crumb = "",
    explorer_location_icon = "assets/icons/ex-server.svg",
    explorer_address = "rp://",
    explorer_address_editing = false,
    explorer_can_back = false,
    explorer_can_forward = false,
    explorer_can_up = false,
    -- O filtro por nome da pasta e das subpastas (Ctrl+F).
    explorer_filtering = false,
    explorer_filter = "",
    -- Renomear no lugar: o caminho do item e o texto digitado.
    explorer_renaming = "",
    explorer_rename_text = "",
    -- A vista da lista: icons | large | details.
    explorer_mode = "icons",
    explorer_sort_mode = "name",
    explorer_summary = "",
    explorer_show_toolbar = true,
    explorer_show_status = true,
    -- O rodapé: o item escolhido e o tom do ponto (ok/bad/warn/info/muted).
    explorer_status = "",
    explorer_status_tone = "none",
    -- Os botões de ação do que está escolhido e da pasta aberta.
    explorer_can_logs = false,
    explorer_deploy_action = "",
    explorer_deploy_label = "",
    explorer_new_action = "",
    explorer_new_label = "",
    explorer_can_paste = false,
    explorer_can_rename = false,
    explorer_can_copy = false,
    explorer_can_properties = false,
    explorer_can_undo = false,
    explorer_can_redo = false,
    -- O diálogo "Novo projeto" e o nome digitado.
    explorer_new_project = false,
    explorer_new_project_name = "",
    explorer_new_project_problem = "",
    -- O projeto de que se cria um ambiente; vazio = o diálogo cria um projeto.
    explorer_new_environment_of = "",
    explorer_can_new_environment = false,
    explorer_can_compare = false,
    -- O projeto com o diálogo de propriedades aberto; vazio = fechado.
    explorer_properties = "",
    explorer_properties_name = "",
    explorer_properties_tab = "general",
    -- O que o projeto é, em pares rótulo/valor, e o tipo dele no subtítulo.
    explorer_properties_kind = "",
    explorer_properties_summary = json.array({}),
    -- Algo em andamento num diálogo: ele não fecha até a resposta.
    explorer_dialog_is_busy = false,
})

-- O cabeçalho e a aba "Geral" do serviço aberto no Explorador
-- (presentation/service_overview.luau).
M.service_overview = app_store("service_overview", {
    overview_name = "",
    overview_icon = "assets/icons/ex-box.svg",
    overview_tone = "none",
    overview_status = "",
    overview_subtitle = "",
    overview_notice = "",
    overview_notice_detail = "",
    overview_provider = json.array({}),
    overview_runtime = json.array({}),
    overview_containers = json.array({}),
    overview_cpu = "—",
    overview_cpu_percent = 0,
    overview_memory = "—",
    overview_memory_percent = 0,
    overview_memory_limit = "",
    overview_replicas = "—",
    overview_replicas_note = "",
    overview_environment_count = 0,
})

M.general = app_store("general", {
    -- Sub-aba do provedor da fonte (git | zip | registry | gitea); o detalhe a
    -- acerta.
    provider_tab = "git",
    compose_volume_options = "",
    registry_picker_repos = "",
    registry_picker_tags = "",
    compose_volume_open = false,
    registry_picker_busy = false,
    registry_picker_image = "",
    registry_picker_message = "",
    service_loading = false,
})

M.infra = app_store("infra", {
    infra_broker_rows = json.array({}),
    infra_database_rows = json.array({}),
    infra_empty = "",
    infra_has_broker = "",
    infra_has_candidates = "",
    infra_has_database = "",
    infra_has_storage = "",
    infra_move_session = "",
    infra_plan_blockers = "",
    infra_plan_changes = "",
    infra_plan_open = false,
    infra_plan_unchanged = "",
    infra_storage_rows = json.array({}),
})

-- O diálogo "Dar acesso" do Explorador (handlers/shell/explorer_grant.luau).
M.explorer_grant = app_store("explorer_grant", {
    grant_is_open = false,
    -- Sobe a cada abertura: é o que limpa os campos.
    grant_session = 0,
    grant_item_id = "",
    grant_item_name = "",
    grant_project_id = "",
    grant_project_path = "",
    grant_project_name = "",
    -- Database | Vhost | Bucket | Instance.
    grant_resource_kind = "",
    grant_suggested_name = "",
    -- O que o projeto já tem neste item, em texto ("" = nada).
    grant_existing = "",
    grant_can_create = true,
    grant_problem = "",
    grant_is_busy = false,
})

M.infra_grant = app_store("infra_grant", {
    infra_project_options = "",
    infra_access_needs_name = "",
})

M.ingress = app_store("ingress", {
    ingress_tab = "domains",
    -- Rotas próprias (domain/routes_store.luau::publish_list).
    custom_routes = json.array({}),
    custom_routes_count = "…",
    host_ports = json.array({}),
    host_ports_count = "…",
    ingress = json.array({}),
    ingress_count = "…",
    route_editor_open = false,
})

M.job = app_store("job", {
    job_tab = "",
    job_description = "",
    job_detail = json.array({}),
    job_form_session = "",
    job_name = "",
    job_runs = json.array({}),
})

M.job_env_panel = app_store("job_env_panel", {
    job_env = json.array({}),
    job_env_count = "",
    job_env_text = "",
    job_env_text_open = false,
    job_secrets = json.array({}),
    job_secrets_count = "",
})

M.job_env_panel_shared = app_store("job_env_panel_shared", {
    header_revision = "",
})

M.job_form = app_store("job_form", {
    new_job_env_count = "",
    new_job_env_rows = json.array({}),
    new_job_env_stamp = "",
})

M.jobs = app_store("jobs", {
    pre_deploy_available_jobs = "",
    pre_deploy_checks = json.array({}),
    pre_deploy_checks_count = "",
    service_jobs_grid = json.array({}),
    service_jobs_linked_count = 0,
})

M.login = app_store("login", {
    -- O token que o login mostra ao abrir: o do servidor usado por último.
    access_key = "",
    -- Falha ao conectar (resolver o token ou falar com o daemon).
    error = "",
    status_line = "",
})

M.maintenance = app_store("maintenance", {
    warm_targets_empty = true,
    runtime_cleanup_last_run_text = "",
    runtime_cleanup_next_run_label = "",
    runtime_cleanup_running = false,
    warm_targets = "[]",
})

M.migrar = app_store("migrar", {
    migration_destinations = "",
    migration_status = "",
    migration_can_finish = false,
    migration_has = false,
    migration_steps = "",
})

-- Onde a janela está: login ou área de trabalho, a visão do mini-app e a aba
-- do serviço aberto.
M.navigation = app_store("navigation", {
    screen = "login",
    view = "desktop",
    tab = "general",
})

-- Janela de logs (motor próprio, aberta por open_window): quem abre semeia
-- `store.log_window.<campo>` no `data`. Ver handlers/windows/log_window.luau.
M.log_window = app_store("log_window", {
    log_window_title = "Logs",
    -- Caminho do SSE a seguir; vazio = só o histórico semeado.
    log_window_stream_url = "",
    -- Histórico inicial que o pai já buscou (lista de {stream?, line,
    -- timestamp}).
    log_window_seed = json.array({}),
    log_window_service_id = "",
    log_window_has_more = false,
    log_window_more_before = "",
    log_window_container_ids = json.array({}),
    -- Execução passada: sem ao vivo, cada linha com a data completa.
    log_window_past = false,
    log_window_logs_text = "",
    log_window_count = 0,
})

-- Janela "Novo job" (motor próprio): os catálogos que a janela principal já
-- buscou e, aberta pela aba Jobs de um serviço, o projeto/serviço gatilho e os
-- secrets que ele empresta. Quem abre semeia `store.new_job_window.<campo>`.
M.new_job_window = app_store("new_job_window", {
    new_job_projects = json.array({}),
    new_job_services = json.array({}),
    new_job_preset_project_id = "",
    new_job_preset_project_name = "",
    new_job_preset_service_id = "",
    new_job_preset_service_name = "",
    new_job_preset_secret_options = json.array({}),
})

-- Janela "Novo serviço" (motor próprio): o que a janela principal semeia ao
-- abri-la (`store.new_service_window.<campo>` no `data`) — o projeto-alvo, o
-- modo infra e o catálogo já buscado. `new_service_templates`
-- é a lista VISÍVEL (a busca a refiltra); a lista inteira fica em
-- `State.new_service_templates_all`.
M.new_service_window = app_store("new_service_window", {
    new_service_project_name = "",
    -- Serviço de infra (sem projeto): esconde os tipos que só valem num
    -- projeto.
    infra_mode = false,
    -- A categoria que o wizard pode criar (database | broker | storage);
    -- vazio = todas.
    infra_category = "",
    new_service_databases = json.array({}),
    new_service_brokers = json.array({}),
    new_service_storages = json.array({}),
    new_service_templates = json.array({}),
    -- Um pacote já em mãos (Exportar para cá, da pasta Rede): o passo
    -- Importar começa analisando-o.
    import_preset_yaml = "",
    import_preset_file = "",
})

-- Janela "Exportar serviço" (motor próprio): o plano (JSON do
-- ServiceExportPlan) e o serviço, semeados por handlers/services/bundle.luau.
M.service_export_window = app_store("service_export_window", {
    export_plan = "{}",
    export_service_id = "",
})

-- Janela "Reordenar serviços" (motor próprio): o projeto e os serviços na
-- ordem atual, semeados por shell/project_services.
M.new_service = app_store("new_service", {
    new_service_busy = false,
    new_service_database_name = "",
    new_service_database_user = "",
    new_service_form_session = "",
    new_service_message = "",
    -- O passo do wizard. Quem abre a janela para importar semeia
    -- "import_form"; o resto começa escolhendo o tipo.
    new_service_step = "pick_type",
    new_service_template_session = "",
})

M.project_env = app_store("project_env", {
    project_env = json.array({}),
    project_env_text = "",
    project_env_text_open = false,
})

M.project_env_shared = app_store("project_env_shared", {
    has_move_target = false,
})

M.project_environments = app_store("project_environments", {
    environment_compare_title = "",
    environment_destroy_name = "",
    environment_destroy_open = false,
    environment_destroy_session = "",
    environment_only_label = "",
    environment_pairs = json.array({}),
    environment_project_env_count = "",
    environment_project_env_rows = json.array({}),
})

M.project_secrets_shared = app_store("project_secrets_shared", {
    project_secrets_count = "…",
})

M.project_services = app_store("project_services", {
    project_databases = json.array({}),
    edit_project_description = "",
    project_databases_count = "",
    project_shared_servers_count = "",
})

M.projects = app_store("projects", {
    -- Quantos serviços há no snapshot; "…" até o primeiro chegar (0 afirmaria
    -- vazio).
    services_count = "…",
})

M.recovery_file_form = app_store("recovery_file_form", {
    recovery_key_generate_label = "",
})

M.recoverykey = app_store("recoverykey", {
    recovery_key_missing = true,
    recovery_key_configured = false,
    recovery_key_generated = false,
    recovery_key_load_error = "",
    recovery_key_private = "",
    recovery_key_public = "",
    recovery_key_saved_message = "",
    recovery_key_warn = false,
    recovery_key_warning = "",
})

M.registry = app_store("registry", {
    -- Endereço do registry embutido, do snapshot (handlers/shell/stream.luau).
    registry_host = "",
    registry_repos = "",
    registry_tokens = "",
    registry_repos_count = "",
    registry_retention_saved_enabled = false,
    registry_retention_saved_keep_last = "10",
    registry_status_enabled = false,
    registry_status_label = "",
    registry_storage_human = "",
    registry_tokens_count = "",
})

M.registry_token_steps = app_store("registry_token_steps", {
    new_registry_token_scopes = "",
    new_registry_token_busy = false,
    new_registry_token_error = "",
    new_registry_token_message = "",
    -- "form" até o token ser criado; "reveal" mostra o segredo.
    new_registry_token_step = "form",
})

M.route_editor = app_store("route_editor", {
    -- Linhas de caminho do editor (domain/routes_store.luau::publish_rules).
    route_form_rules = json.array({}),
    route_rules_stamp = 0,
    route_project_options = "",
    route_editor_error = "",
    route_editor_title = "",
})

M.schedules = app_store("schedules", {
    jobs_count = "…",
    jobs_grid = json.array({}),
})

M.service = app_store("service", {
    service_name = "",
    migration_default_database = "",
    service_can_migrate = false,
    service_databases_tab = false,
    service_deploy_elapsed = "",
    service_deploy_running = false,
    service_description = "",
    service_description_message = "",
    service_error = "",
    service_general_session = "",
    service_jobs_count = 0,
    service_pending_deploy_visible = false,
    service_port_suggestions = "",
    service_port_suggestions_count = "",
    service_project = "",
    service_project_id = "",
    service_warm_color = "",
    service_warm_label = "",
    service_warm_reason = "",
    service_warm_visible = false,
    service_repo_problem = false,
    service_repo_label = "",
    service_repo_color = "#8B949E",
    service_repo_reason = "",
})

M.service_shared = app_store("service_shared", {
    service_is_infra = false,
})

M.settings = app_store("settings", {
    -- Avança quando a recuperação termina: a aba Recover se refaz.
    recover_rev = 0,
    settings_tab = "",
    gitea_count = "",
    runtime_cleanup_form = "",
})

M.shell = app_store("shell", {
    -- O spec do serviço aberto (handlers/services/detail/links.luau); chega às
    -- abas por prop.
    service_spec = {} :: { [string]: unknown },
    connected_server = "",
    daemon_version = "",
    -- A área de trabalho, carregada depois do login (shell_loader.luau).
    shell_component = "Desktop",
    shell_is_ready = false,
    shell_error_message = "",
})

-- A ordenação de cada tabela ("coluna asc" | "coluna desc"): a própria tabela
-- grava (`::sort = @x`). No store, e não no estado do ViewModel, para
-- sobreviver a trocar de aba.
M.table_sort = app_store("table_sort", {
    deployments_sort = "",
    monitoring_sort = "",
    runtime_containers_sort = "",
    runtime_images_sort = "",
    runtime_volumes_sort = "",
    runtime_networks_sort = "",
    registry_repos_sort = "",
    registry_tags_sort = "",
    ingress_sort = "",
    host_ports_sort = "",
    deploy_engine_recent_sort = "",
})

M.template_form = app_store("template_form", {
    -- O que se digitou em cada variável do template: JSON { idx: valor }.
    new_service_template_values = "{}",
    new_service_template_name = "",
    new_service_template_vars = json.array({}),
})

M.updates = app_store("updates", {
    update_install_command = "",
    update_release_url = "",
    update_app_apply_hint = "",
    update_app_current_version = "",
    update_checked_at_label = "",
    update_current_version = "",
    update_is_helper_available = false,
    update_latest_version = "",
    update_message = "",
    update_progress_message = "",
})

M.updates_shared = app_store("updates_shared", {
    update_app_manual_command = "",
    update_app_percent = 0,
    update_app_can_update = false,
    update_app_is_available = false,
    update_app_latest_version = "",
    update_app_message = "",
    update_app_running = false,
})

M.updates_shared_2 = app_store("updates_shared_2", {
    update_is_available = false,
})

M.volumes = app_store("volumes", {
    volumes_count = "…",
    volumes_adopt_open = false,
    volumes_rows = json.array({}),
})

M.web = app_store("web", {
    server_mcp_command = "",
    server_mcp_command_codex = "",
    server_mcp_command_gemini = "",
    server_mcp_https_url = "",
    server_access_key_short = "",
    server_settings_email = "",
    server_settings_registry_domain = "",
})

-- A rede entre servidores (docs/plano-rede-entre-servidores.md): a aba
-- Settings → Servidores, o serviço remoto aberto no Explorador e o
-- formulário "Conectar serviço remoto" da aba Avançado.
M.remote_servers = app_store("remote_servers", {
    remote_servers_rows = json.array({}),
    remote_servers_count = "0",
    remote_servers_message = "",
})

M.network = app_store("network", {
    network_server_id = "",
    network_service_id = "",
    network_project_id = "",
    network_server_name = "",
    network_project_name = "",
    network_service_name = "",
    network_service_type = "",
    network_service_status = "",
    network_service_tone = "muted",
    network_service_pairs = json.array({}),
    network_has_addresses = false,
    network_server_warning = "",
    -- Opções de `select`: texto JSON, que é o que o widget lê.
    network_local_projects = "[]",
    network_local_project_id = "",
    network_local_services = "[]",
    network_local_service_id = "",
    network_message = "",
})

-- O remoto que "Conectar a serviço local" deixa escolhido para o formulário
-- da aba Avançado do serviço daqui (`servidor|projeto|serviço`).
M.remote_link_prefill = app_store("remote_link_prefill", {
    remote_link_prefill = "",
})

M.containers_shared_2 = app_store("containers_shared_2", {
    runtime_containers_count = "",
})

M.deploy_engine = app_store("deploy_engine", {
    deploy_engine_tab = "fila",
    deploy_engine_failed_24h = "…",
    deploy_engine_success_24h = "…",
    deploy_engine_total_24h = "…",
    deploy_engine_uptime = "",
})

M.deploy_engine_shared_3 = app_store("deploy_engine_shared_3", {
    deploy_engine_active_count = "…",
})

M.gitsync_form_shared = app_store("gitsync_form_shared", {
    gitea_providers = "",
})

M.historico = app_store("historico", {
    deploy_engine_recent = json.array({}),
})

M.images_shared = app_store("images_shared", {
    runtime_images_count = "…",
})

M.infra_move_picker = app_store("infra_move_picker", {
    infra_candidate_options = "",
})

M.job_form_shared = app_store("job_form_shared", {
    weekdays = "",
})

M.monitoring = app_store("monitoring", {
    host_cpu = "",
    host_cpu_percent = 0,
    host_disk = "",
    host_disk_percent = 0,
    host_load = "",
    host_memory = "",
    host_memory_percent = 0,
    monitoring = json.array({}),
})

M.move_target_picker = app_store("move_target_picker", {
    project_service_options = "[]",
})

M.networks_shared = app_store("networks_shared", {
    runtime_networks_count = "…",
})

M.new_job_env_add = app_store("new_job_env_add", {
    new_job_env_secret_options = "",
})

M.new_shared_database = app_store("new_shared_database", {
    service_shared_database_projects = json.array({}),
})

-- A tela Notificações: a aba, o formulário de lembrete aberto (um id, "new" ou
-- "") e as listas, refeitas quando algo muda no daemon
-- (handlers/notifications/notifications.luau).
M.notifications = app_store("notifications", {
    notifications_tab = "inbox",
    notifications_editing = "",
    notifications_unread_only = false,
    notifications_rows = json.array({}),
    notifications_has_unread = false,
    notifications_has_more = false,
    notifications_failure = "",
    reminders_rows = json.array({}),
    reminders_failure = "",
})

M.project_databases = app_store("project_databases", {
    project_shared_servers = json.array({}),
})

M.route_rule = app_store("route_rule", {
    route_service_options = "",
})

M.running = app_store("running", {
    running = json.array({}),
    running_count = "",
})

M.runtime_shared = app_store("runtime_shared", {
    runtime_tab = "containers",
    -- Avança a cada snapshot: as abas do Runtime refazem as listas quando
    -- muda.
    snap_rev = 0,
    runtime_volumes_count = "…",
})

M.service_shared_2 = app_store("service_shared_2", {
    daemon_uptime = "",
    services_label = "",
})

M.settings_shared = app_store("settings_shared", {
    server_settings_public_base = "",
})

M.volume_attach = app_store("volume_attach", {
    service_volume_options = "",
})

M.api = app_store("api", {
    api_url = "",
})

M.credential = app_store("credential", {
    api_token = "",
})

M.selection_service = app_store("selection_service", {
    selected_service = "",
})

M.selection_project = app_store("selection_project", {
    selected_project_id = "",
})

M.selection_job = app_store("selection_job", {
    selected_job = "",
})

M.state_git = app_store("state_git", {
    state_git_mode = "off",
    state_git_is_enabled = false,
    state_git_is_sync = false,
    state_git_is_configured = false,
    state_git_git_missing = false,
    state_git_recovery_missing = false,
    state_git_last_commit_label = "—",
    state_git_last_push_label = "—",
    state_git_last_fetch_label = "—",
    state_git_ahead_behind_label = "0 / 0",
    state_git_last_error = "",
    state_git_paused_reason = "",
    state_git_is_paused = false,
    state_git_rejected_label = "",
    state_git_rejected_reason = "",
    state_git_has_rejected = false,
    state_git_removed = json.array({}),
    state_git_removed_count = 0,
    state_git_audit = json.array({}),
    state_git_audit_count = 0,
    state_git_form_mode = "off",
    state_git_form_remote = "",
    state_git_form_branch = "main",
    state_git_form_provider_id = "",
    state_git_message = "",
})

M.state_git_alert = app_store("state_git_alert", {
    state_git_alert_message = "",
})

-- O que `presentation/state_git.context` devolve, espalhado pelos dois stores.
function M.publish_state_git(values: { [string]: any }): ()
    for key, value in values do
        local target: any = if key == "state_git_alert_message"
            then M.state_git_alert
            else M.state_git
        target.set(key, value)
    end
end

-- A lista de stores de um ViewModel: `store = Stores.of(Stores.a, Stores.b)`.
-- Uma tabela literal com stores de tipos diferentes não tipa no luau-lsp.
function M.of(...: unknown): { unknown }
    return { ... }
end

return table.freeze(M)
