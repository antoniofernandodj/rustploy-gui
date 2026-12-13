--!nonstrict
-- Os testes semeiam e leem estado de tela por nome. O que está num `app_store`
-- (views/scripts/infra/screen_stores.luau) mora no contexto sob
-- `store.<nome>.<campo>`: este adaptador traduz o nome nas sementes, no `set`
-- e no `get`.

-- campo = { chave no contexto, padrão como o `get` o devolveria }
local CAMPOS = {
    export_plan = { "store.service_export_window.export_plan", "{}" },
    export_service_id = {
        "store.service_export_window.export_service_id",
        "",
    },
    reorder_project_id = {
        "store.services_reorder_window.reorder_project_id",
        "",
    },
    reorder_items = { "store.services_reorder_window.reorder_items", "[]" },
    new_service_project_name = {
        "store.new_service_window.new_service_project_name",
        "",
    },
    infra_mode = { "store.new_service_window.infra_mode", "false" },
    new_service_start = { "store.new_service_window.new_service_start", "" },
    new_service_databases = {
        "store.new_service_window.new_service_databases",
        "[]",
    },
    new_service_brokers = {
        "store.new_service_window.new_service_brokers",
        "[]",
    },
    new_service_storages = {
        "store.new_service_window.new_service_storages",
        "[]",
    },
    new_service_templates = {
        "store.new_service_window.new_service_templates",
        "[]",
    },
    new_job_projects = { "store.new_job_window.new_job_projects", "[]" },
    new_job_services = { "store.new_job_window.new_job_services", "[]" },
    new_job_preset_project_id = {
        "store.new_job_window.new_job_preset_project_id",
        "",
    },
    new_job_preset_project_name = {
        "store.new_job_window.new_job_preset_project_name",
        "",
    },
    new_job_preset_service_id = {
        "store.new_job_window.new_job_preset_service_id",
        "",
    },
    new_job_preset_service_name = {
        "store.new_job_window.new_job_preset_service_name",
        "",
    },
    new_job_preset_secret_options = {
        "store.new_job_window.new_job_preset_secret_options",
        "[]",
    },
    registry_host = { "store.registry.registry_host", "" },
    log_window_title = { "store.log_window.log_window_title", "Logs" },
    log_window_stream_url = { "store.log_window.log_window_stream_url", "" },
    log_window_seed = { "store.log_window.log_window_seed", "[]" },
    log_window_service_id = { "store.log_window.log_window_service_id", "" },
    log_window_has_more = { "store.log_window.log_window_has_more", "false" },
    log_window_more_before = { "store.log_window.log_window_more_before", "" },
    log_window_container_ids = {
        "store.log_window.log_window_container_ids",
        "[]",
    },
    log_window_past = { "store.log_window.log_window_past", "false" },
    log_window_logs_text = { "store.log_window.log_window_logs_text", "" },
    log_window_count = { "store.log_window.log_window_count", "0" },
    screen = { "store.navigation.screen", "login" },
    view = { "store.navigation.view", "deployments" },
    tab = { "store.navigation.tab", "general" },
    access_key = { "store.login.access_key", "" },
    deployments_sort = { "store.table_sort.deployments_sort", "" },
    monitoring_sort = { "store.table_sort.monitoring_sort", "" },
    runtime_containers_sort = {
        "store.table_sort.runtime_containers_sort",
        "",
    },
    runtime_images_sort = { "store.table_sort.runtime_images_sort", "" },
    runtime_volumes_sort = { "store.table_sort.runtime_volumes_sort", "" },
    runtime_networks_sort = { "store.table_sort.runtime_networks_sort", "" },
    registry_repos_sort = { "store.table_sort.registry_repos_sort", "" },
    registry_tags_sort = { "store.table_sort.registry_tags_sort", "" },
    ingress_sort = { "store.table_sort.ingress_sort", "" },
    host_ports_sort = { "store.table_sort.host_ports_sort", "" },
    deploy_engine_recent_sort = {
        "store.table_sort.deploy_engine_recent_sort",
        "",
    },
    provider_tab = { "store.general.provider_tab", "git" },
    runtime_tab = { "store.runtime_shared.runtime_tab", "containers" },
    ingress_tab = { "store.ingress.ingress_tab", "domains" },
    deploy_engine_tab = { "store.deploy_engine.deploy_engine_tab", "fila" },
    project_tab = { "store.project_services.project_tab", "services" },
    custom_routes = { "store.ingress.custom_routes", "[]" },
    custom_routes_count = { "store.ingress.custom_routes_count", "…" },
    route_form_rules = { "store.route_editor.route_form_rules", "[]" },
    route_rules_stamp = { "store.route_editor.route_rules_stamp", "0" },
    error = { "store.login.error", "" },
    service_name = { "store.service.service_name", "" },
    service_spec = { "store.shell.service_spec", "{}" },
    services_count = { "store.projects.services_count", "…" },
    snap_rev = { "store.runtime_shared.snap_rev", "0" },
    recover_rev = { "store.settings.recover_rev", "0" },
    server_mcp_command = { "store.web.server_mcp_command", "" },
    server_mcp_command_codex = { "store.web.server_mcp_command_codex", "" },
    server_mcp_command_gemini = { "store.web.server_mcp_command_gemini", "" },
    language_english_class = { "store.language.language_english_class", "" },
    language_portuguese_class = {
        "store.language.language_portuguese_class",
        "",
    },
    project_env_secret_options = {
        "store.env_secret_options.project_env_secret_options",
        "[]",
    },
    service_env_secret_options = {
        "store.env_secret_options.service_env_secret_options",
        "[]",
    },
    job_env_secret_options = {
        "store.env_secret_options.job_env_secret_options",
        "[]",
    },
    state_git_mode = { "store.state_git.state_git_mode", "off" },
    state_git_is_enabled = { "store.state_git.state_git_is_enabled", "false" },
    state_git_is_sync = { "store.state_git.state_git_is_sync", "false" },
    state_git_is_configured = {
        "store.state_git.state_git_is_configured",
        "false",
    },
    state_git_git_missing = {
        "store.state_git.state_git_git_missing",
        "false",
    },
    state_git_recovery_missing = {
        "store.state_git.state_git_recovery_missing",
        "false",
    },
    state_git_last_commit_label = {
        "store.state_git.state_git_last_commit_label",
        "—",
    },
    state_git_last_push_label = {
        "store.state_git.state_git_last_push_label",
        "—",
    },
    state_git_last_fetch_label = {
        "store.state_git.state_git_last_fetch_label",
        "—",
    },
    state_git_ahead_behind_label = {
        "store.state_git.state_git_ahead_behind_label",
        "0 / 0",
    },
    state_git_last_error = { "store.state_git.state_git_last_error", "" },
    state_git_paused_reason = {
        "store.state_git.state_git_paused_reason",
        "",
    },
    state_git_is_paused = { "store.state_git.state_git_is_paused", "false" },
    state_git_rejected_label = {
        "store.state_git.state_git_rejected_label",
        "",
    },
    state_git_rejected_reason = {
        "store.state_git.state_git_rejected_reason",
        "",
    },
    state_git_has_rejected = {
        "store.state_git.state_git_has_rejected",
        "false",
    },
    state_git_removed = { "store.state_git.state_git_removed", "[]" },
    state_git_removed_count = {
        "store.state_git.state_git_removed_count",
        "0",
    },
    state_git_audit = { "store.state_git.state_git_audit", "[]" },
    state_git_audit_count = { "store.state_git.state_git_audit_count", "0" },
    state_git_form_mode = { "store.state_git.state_git_form_mode", "off" },
    state_git_form_remote = { "store.state_git.state_git_form_remote", "" },
    state_git_form_branch = {
        "store.state_git.state_git_form_branch",
        "main",
    },
    state_git_form_provider_id = {
        "store.state_git.state_git_form_provider_id",
        "",
    },
    state_git_message = { "store.state_git.state_git_message", "" },
    state_git_alert_message = {
        "store.state_git_alert.state_git_alert_message",
        "",
    },
    compose_volume_open = { "store.general.compose_volume_open", "false" },
    compose_volume_options = { "store.general.compose_volume_options", "" },
    connected_server = { "store.shell.connected_server", "" },
    daemon_uptime = { "store.service_shared_2.daemon_uptime", "" },
    daemon_version = { "store.shell.daemon_version", "" },
    data_backup_blocked = { "store.dados.data_backup_blocked", "" },
    data_backup_checks = { "store.dados.data_backup_checks", "" },
    data_backup_enabled = { "store.dados.data_backup_enabled", "false" },
    data_backup_hours = { "store.dados.data_backup_hours", "6" },
    data_backup_keep = { "store.dados.data_backup_keep", "7" },
    data_backup_kind = { "store.dados.data_backup_kind", "daily" },
    data_backup_list_error = { "store.dados.data_backup_list_error", "" },
    data_backup_next = { "store.backup_policy.data_backup_next", "" },
    data_backup_ready = { "store.dados.data_backup_ready", "false" },
    data_backup_run_label = { "store.dados.data_backup_run_label", "" },
    data_backup_running = { "store.dados.data_backup_running", "false" },
    data_backup_session = { "store.dados.data_backup_session", "" },
    data_backup_stop = { "store.dados.data_backup_stop", "true" },
    data_backup_time = { "store.dados.data_backup_time", "03:00" },
    data_backup_weekday = { "store.dados.data_backup_weekday", "0" },
    data_backups = { "store.dados.data_backups", "[]" },
    data_backups_count = { "store.dados.data_backups_count", "0" },
    data_blocked = { "store.dados.data_blocked", "" },
    data_can_export = { "store.dados.data_can_export", "false" },
    data_encrypt = { "store.dados.data_encrypt", "false" },
    data_export_session = { "store.dados.data_export_session", "" },
    data_file_name = { "store.dados.data_file_name", "" },
    data_loading = { "store.executando_shared.data_loading", "true" },
    data_message = { "store.dados.data_message", "" },
    data_notes_text = { "store.dados.data_notes_text", "" },
    data_parts_text = { "store.dados.data_parts_text", "" },
    data_preview_text = { "store.dados.data_preview_text", "" },
    data_result_text = { "store.dados.data_result_text", "" },
    deploy_engine_active = { "store.executando.deploy_engine_active", "[]" },
    deploy_engine_active_count = {
        "store.deploy_engine_shared_3.deploy_engine_active_count",
        "…",
    },
    deploy_engine_detail_open = {
        "store.executando.deploy_engine_detail_open",
        "false",
    },
    deploy_engine_detail_rows = {
        "store.executando.deploy_engine_detail_rows",
        "",
    },
    deploy_engine_detail_steps = {
        "store.executando.deploy_engine_detail_steps",
        "[]",
    },
    deploy_engine_detail_title = {
        "store.executando.deploy_engine_detail_title",
        "",
    },
    deploy_engine_failed_24h = {
        "store.deploy_engine.deploy_engine_failed_24h",
        "…",
    },
    deploy_engine_paused = { "store.fila.deploy_engine_paused", "false" },
    deploy_engine_queued = { "store.fila.deploy_engine_queued", "[]" },
    deploy_engine_queued_count = {
        "store.deploy_engine_shared.deploy_engine_queued_count",
        "",
    },
    deploy_engine_recent = { "store.historico.deploy_engine_recent", "[]" },
    deploy_engine_recent_count = {
        "store.deploy_engine_shared_2.deploy_engine_recent_count",
        "…",
    },
    deploy_engine_success_24h = {
        "store.deploy_engine.deploy_engine_success_24h",
        "…",
    },
    deploy_engine_total_24h = {
        "store.deploy_engine.deploy_engine_total_24h",
        "…",
    },
    deploy_engine_uptime = { "store.deploy_engine.deploy_engine_uptime", "" },
    deployments = { "store.deployments_2.deployments", "[]" },
    deployments_message = { "store.deployments_2.deployments_message", "" },
    edit_project_description = {
        "store.project_services.edit_project_description",
        "",
    },
    edit_project_name = { "store.project_services.edit_project_name", "" },
    edit_service_name = { "store.service.edit_service_name", "" },
    env_text_open = { "store.environment.env_text_open", "false" },
    environment_compare_title = {
        "store.project_environments.environment_compare_title",
        "",
    },
    environment_destroy_hint = {
        "store.destroy_environment.environment_destroy_hint",
        "",
    },
    environment_destroy_name = {
        "store.project_environments.environment_destroy_name",
        "",
    },
    environment_destroy_open = {
        "store.project_environments.environment_destroy_open",
        "false",
    },
    environment_destroy_session = {
        "store.project_environments.environment_destroy_session",
        "",
    },
    environment_destroy_title = {
        "store.destroy_environment.environment_destroy_title",
        "",
    },
    environment_is_environment = {
        "store.project_environments.environment_is_environment",
        "false",
    },
    environment_list = { "store.project_environments.environment_list", "[]" },
    environment_only_label = {
        "store.project_environments.environment_only_label",
        "",
    },
    environment_pairs = {
        "store.project_environments.environment_pairs",
        "[]",
    },
    environment_project_env_count = {
        "store.project_environments.environment_project_env_count",
        "",
    },
    environment_project_env_rows = {
        "store.project_environments.environment_project_env_rows",
        "[]",
    },
    error_new_service_name = {
        "store.app_form_shared.error_new_service_name",
        "",
    },
    export_error = { "store.export_actions.export_error", "" },
    export_message = { "store.export_actions.export_message", "" },
    gitea_count = { "store.settings.gitea_count", "" },
    gitea_providers = { "store.gitsync_form_shared.gitea_providers", "" },
    has_move_target = { "store.project_env_shared.has_move_target", "false" },
    header_revision = { "store.job_env_panel_shared.header_revision", "" },
    host_cpu = { "store.monitoring.host_cpu", "" },
    host_disk = { "store.monitoring.host_disk", "" },
    host_load = { "store.monitoring.host_load", "" },
    host_memory = { "store.monitoring.host_memory", "" },
    host_ports = { "store.ingress.host_ports", "[]" },
    host_ports_count = { "store.ingress.host_ports_count", "…" },
    infra_access_is_bucket = { "store.access.infra_access_is_bucket", "" },
    infra_access_needs_name = {
        "store.infra_grant.infra_access_needs_name",
        "",
    },
    infra_access_rows = { "store.access.infra_access_rows", "[]" },
    infra_broker_rows = { "store.infra.infra_broker_rows", "[]" },
    infra_candidate_options = {
        "store.infra_move_picker.infra_candidate_options",
        "",
    },
    infra_database_rows = { "store.infra.infra_database_rows", "[]" },
    infra_empty = { "store.infra.infra_empty", "" },
    infra_has_broker = { "store.infra.infra_has_broker", "" },
    infra_has_candidates = { "store.infra.infra_has_candidates", "" },
    infra_has_database = { "store.infra.infra_has_database", "" },
    infra_has_storage = { "store.infra.infra_has_storage", "" },
    infra_move_session = { "store.infra.infra_move_session", "" },
    infra_plan_blockers = { "store.infra.infra_plan_blockers", "" },
    infra_plan_changes = { "store.infra.infra_plan_changes", "" },
    infra_plan_open = { "store.infra.infra_plan_open", "false" },
    infra_plan_unchanged = { "store.infra.infra_plan_unchanged", "" },
    infra_project_options = { "store.infra_grant.infra_project_options", "" },
    infra_storage_rows = { "store.infra.infra_storage_rows", "[]" },
    ingress = { "store.ingress.ingress", "[]" },
    ingress_count = { "store.ingress.ingress_count", "…" },
    job_description = { "store.job.job_description", "" },
    job_detail = { "store.job.job_detail", "[]" },
    job_env = { "store.job_env_panel.job_env", "[]" },
    job_env_count = { "store.job_env_panel.job_env_count", "" },
    job_env_text = { "store.job_env_panel.job_env_text", "" },
    job_env_text_open = { "store.job_env_panel.job_env_text_open", "false" },
    job_form_session = { "store.job.job_form_session", "" },
    job_name = { "store.job.job_name", "" },
    job_name_readonly = { "store.job.job_name_readonly", "false" },
    job_runs = { "store.job.job_runs", "[]" },
    job_secrets = { "store.job_env_panel.job_secrets", "[]" },
    job_secrets_count = { "store.job_env_panel.job_secrets_count", "" },
    job_section = { "store.shell.job_section", "" },
    job_tab = { "store.job.job_tab", "" },
    jobs_count = { "store.schedules.jobs_count", "…" },
    jobs_grid = { "store.schedules.jobs_grid", "[]" },
    menu = { "store.shell.menu", "true" },
    migration_can_finish = { "store.migrar.migration_can_finish", "false" },
    migration_default_database = {
        "store.service.migration_default_database",
        "",
    },
    migration_destinations = { "store.migrar.migration_destinations", "" },
    migration_has = { "store.migrar.migration_has", "false" },
    migration_status = { "store.migrar.migration_status", "" },
    migration_steps = { "store.migrar.migration_steps", "" },
    monitoring = { "store.monitoring.monitoring", "[]" },
    new_job_env_count = { "store.job_form.new_job_env_count", "" },
    new_job_env_rows = { "store.job_form.new_job_env_rows", "[]" },
    new_job_env_secret_options = {
        "store.new_job_env_add.new_job_env_secret_options",
        "",
    },
    new_job_env_stamp = { "store.job_form.new_job_env_stamp", "" },
    new_project_busy = {
        "store.new_project_fields.new_project_busy",
        "false",
    },
    new_project_error = { "store.new_project_fields.new_project_error", "" },
    new_project_message = {
        "store.new_project_fields.new_project_message",
        "",
    },
    new_registry_token_busy = {
        "store.registry_token_steps.new_registry_token_busy",
        "false",
    },
    new_registry_token_error = {
        "store.registry_token_steps.new_registry_token_error",
        "",
    },
    new_registry_token_message = {
        "store.registry_token_steps.new_registry_token_message",
        "",
    },
    new_registry_token_scopes = {
        "store.registry_token_steps.new_registry_token_scopes",
        "",
    },
    new_registry_token_step = {
        "store.registry_token_steps.new_registry_token_step",
        "",
    },
    new_service_busy = { "store.new_service.new_service_busy", "false" },
    new_service_database_has_dbname = {
        "store.database_form.new_service_database_has_dbname",
        "false",
    },
    new_service_database_has_password = {
        "store.database_form.new_service_database_has_password",
        "false",
    },
    new_service_database_has_replica = {
        "store.database_form.new_service_database_has_replica",
        "false",
    },
    new_service_database_has_rootpw = {
        "store.database_form.new_service_database_has_rootpw",
        "false",
    },
    new_service_database_has_user = {
        "store.database_form.new_service_database_has_user",
        "false",
    },
    new_service_database_label = {
        "store.database_form.new_service_database_label",
        "",
    },
    new_service_database_name = {
        "store.new_service.new_service_database_name",
        "",
    },
    new_service_database_user = {
        "store.new_service.new_service_database_user",
        "",
    },
    new_service_form_session = {
        "store.new_service.new_service_form_session",
        "",
    },
    new_service_image = { "store.database_form.new_service_image", "" },
    new_service_message = { "store.new_service.new_service_message", "" },
    new_service_step = { "store.new_service.new_service_step", "" },
    new_service_template_name = {
        "store.template_form.new_service_template_name",
        "",
    },
    new_service_template_session = {
        "store.new_service.new_service_template_session",
        "",
    },
    new_service_template_vars = {
        "store.template_form.new_service_template_vars",
        "[]",
    },
    pre_deploy_available_jobs = { "store.jobs.pre_deploy_available_jobs", "" },
    pre_deploy_checks = { "store.jobs.pre_deploy_checks", "[]" },
    pre_deploy_checks_count = { "store.jobs.pre_deploy_checks_count", "" },
    project_action_message = {
        "store.project_services.project_action_message",
        "",
    },
    project_can_delete = { "store.project_services.project_can_delete", "" },
    project_databases = { "store.project_services.project_databases", "" },
    project_databases_count = {
        "store.project_services.project_databases_count",
        "",
    },
    project_env = { "store.project_env.project_env", "[]" },
    project_env_count = { "store.project_services.project_env_count", "…" },
    project_env_text = { "store.project_env.project_env_text", "" },
    project_env_text_open = {
        "store.project_env.project_env_text_open",
        "false",
    },
    project_jobs_count = {
        "store.project_jobs_shared.project_jobs_count",
        "…",
    },
    project_jobs_grid = { "store.project_jobs.project_jobs_grid", "[]" },
    project_loading = { "store.project_services.project_loading", "false" },
    project_rows = { "store.projects.project_rows", "[]" },
    project_secrets = { "store.add_env_form_shared.project_secrets", "[]" },
    project_secrets_count = {
        "store.project_secrets_shared.project_secrets_count",
        "…",
    },
    project_service_options = {
        "store.move_target_picker.project_service_options",
        "[]",
    },
    project_services = { "store.project_services.project_services", "[]" },
    project_shared_servers = {
        "store.project_databases.project_shared_servers",
        "",
    },
    project_shared_servers_count = {
        "store.project_services.project_shared_servers_count",
        "",
    },
    projects_count = { "store.projects_shared.projects_count", "…" },
    recovery_key_configured = {
        "store.recoverykey.recovery_key_configured",
        "false",
    },
    recovery_key_generate_label = {
        "store.recovery_file_form.recovery_key_generate_label",
        "",
    },
    recovery_key_generated = {
        "store.recoverykey.recovery_key_generated",
        "false",
    },
    recovery_key_load_error = {
        "store.recoverykey.recovery_key_load_error",
        "",
    },
    recovery_key_missing = {
        "store.recoverykey.recovery_key_missing",
        "true",
    },
    recovery_key_private = { "store.recoverykey.recovery_key_private", "" },
    recovery_key_public = { "store.recoverykey.recovery_key_public", "" },
    recovery_key_saved_message = {
        "store.recoverykey.recovery_key_saved_message",
        "",
    },
    recovery_key_warn = { "store.recoverykey.recovery_key_warn", "false" },
    recovery_key_warning = { "store.recoverykey.recovery_key_warning", "" },
    registry_picker_busy = { "store.general.registry_picker_busy", "false" },
    registry_picker_image = { "store.general.registry_picker_image", "" },
    registry_picker_message = { "store.general.registry_picker_message", "" },
    registry_picker_repos = { "store.general.registry_picker_repos", "" },
    registry_picker_tags = { "store.general.registry_picker_tags", "" },
    registry_repos = { "store.registry.registry_repos", "" },
    registry_repos_count = { "store.registry.registry_repos_count", "" },
    registry_retention_saved_enabled = {
        "store.registry.registry_retention_saved_enabled",
        "false",
    },
    registry_retention_saved_keep_last = {
        "store.registry.registry_retention_saved_keep_last",
        "10",
    },
    registry_status_enabled = {
        "store.registry.registry_status_enabled",
        "false",
    },
    registry_status_label = { "store.registry.registry_status_label", "" },
    registry_storage_human = { "store.registry.registry_storage_human", "" },
    registry_tokens = { "store.registry.registry_tokens", "" },
    registry_tokens_count = { "store.registry.registry_tokens_count", "" },
    release_diff_can_rollback = {
        "store.deployments.release_diff_can_rollback",
        "",
    },
    release_diff_groups = { "store.deployments.release_diff_groups", "[]" },
    release_diff_is_empty = { "store.deployments.release_diff_is_empty", "" },
    release_diff_open = { "store.deployments.release_diff_open", "false" },
    release_diff_release_id = {
        "store.deployments.release_diff_release_id",
        "",
    },
    release_diff_title = { "store.deployments.release_diff_title", "" },
    route_editor_error = { "store.route_editor.route_editor_error", "" },
    route_editor_open = { "store.ingress.route_editor_open", "false" },
    route_editor_title = { "store.route_editor.route_editor_title", "" },
    route_project_options = { "store.route_editor.route_project_options", "" },
    route_service_options = { "store.route_rule.route_service_options", "" },
    running = { "store.running.running", "[]" },
    running_count = { "store.running.running_count", "" },
    runtime_cleanup_form = { "store.settings.runtime_cleanup_form", "" },
    runtime_cleanup_last_run_text = {
        "store.maintenance.runtime_cleanup_last_run_text",
        "",
    },
    runtime_cleanup_next_run_label = {
        "store.maintenance.runtime_cleanup_next_run_label",
        "",
    },
    runtime_cleanup_running = {
        "store.maintenance.runtime_cleanup_running",
        "false",
    },
    runtime_containers_count = {
        "store.containers_shared_2.runtime_containers_count",
        "",
    },
    runtime_images_count = {
        "store.images_shared.runtime_images_count",
        "…",
    },
    runtime_message = { "store.containers_shared.runtime_message", "" },
    runtime_networks_count = {
        "store.networks_shared.runtime_networks_count",
        "…",
    },
    runtime_volumes_count = {
        "store.runtime_shared.runtime_volumes_count",
        "…",
    },
    server_access_key_short = { "store.web.server_access_key_short", "" },
    server_settings_email = { "store.web.server_settings_email", "" },
    server_settings_public_base = {
        "store.settings_shared.server_settings_public_base",
        "",
    },
    server_settings_registry_domain = {
        "store.web.server_settings_registry_domain",
        "",
    },
    service_action_color = { "store.service.service_action_color", "" },
    service_action_message = {
        "store.advanced_shared_2.service_action_message",
        "",
    },
    service_can_migrate = { "store.service.service_can_migrate", "false" },
    service_can_share = { "store.connection.service_can_share", "false" },
    service_databases_tab = { "store.service.service_databases_tab", "false" },
    service_deploy_elapsed = { "store.service.service_deploy_elapsed", "" },
    service_deploy_running = {
        "store.service.service_deploy_running",
        "false",
    },
    service_deployments = { "store.deployments.service_deployments", "[]" },
    service_deployments_count = {
        "store.deployments.service_deployments_count",
        "",
    },
    service_description = { "store.service.service_description", "" },
    service_description_message = {
        "store.service.service_description_message",
        "",
    },
    service_env = { "store.environment.service_env", "[]" },
    service_error = { "store.service.service_error", "" },
    service_general_session = { "store.service.service_general_session", "" },
    service_is_infra = { "store.service_shared.service_is_infra", "false" },
    service_jobs_count = { "store.service.service_jobs_count", "0" },
    service_jobs_grid = { "store.jobs.service_jobs_grid", "[]" },
    service_jobs_linked_count = {
        "store.jobs.service_jobs_linked_count",
        "0",
    },
    service_loading = { "store.general.service_loading", "false" },
    service_pending_deploy_visible = {
        "store.service.service_pending_deploy_visible",
        "false",
    },
    service_port_suggestions = {
        "store.service.service_port_suggestions",
        "",
    },
    service_port_suggestions_count = {
        "store.service.service_port_suggestions_count",
        "",
    },
    service_project = { "store.service.service_project", "" },
    service_project_id = { "store.service.service_project_id", "" },
    service_secrets = { "store.environment.service_secrets", "[]" },
    service_secrets_count = { "store.environment.service_secrets_count", "" },
    service_shared = { "store.connection_shared.service_shared", "false" },
    service_shared_database_projects = {
        "store.new_shared_database.service_shared_database_projects",
        "",
    },
    service_shared_databases = {
        "store.databases.service_shared_databases",
        "",
    },
    service_shared_databases_count = {
        "store.databases.service_shared_databases_count",
        "",
    },
    service_source_kind = { "store.advanced_shared.service_source_kind", "" },
    service_status_color = { "store.service.service_status_color", "" },
    service_status_label = { "store.service.service_status_label", "" },
    service_volume_count = { "store.dados.service_volume_count", "" },
    service_volume_options = {
        "store.volume_attach.service_volume_options",
        "",
    },
    service_volume_rows = { "store.dados.service_volume_rows", "[]" },
    service_volumes_supported = {
        "store.dados.service_volumes_supported",
        "",
    },
    service_warm_after_cleanup = {
        "store.advanced.service_warm_after_cleanup",
        "false",
    },
    service_warm_choice_locked = {
        "store.advanced.service_warm_choice_locked",
        "true",
    },
    service_warm_choice_locked_reason = {
        "store.advanced.service_warm_choice_locked_reason",
        "",
    },
    service_warm_choice_present = {
        "store.advanced.service_warm_choice_present",
        "false",
    },
    service_warm_color = { "store.service.service_warm_color", "" },
    service_warm_label = { "store.service.service_warm_label", "" },
    service_warm_reason = { "store.service.service_warm_reason", "" },
    service_warm_visible = { "store.service.service_warm_visible", "false" },
    service_webhook_supported = {
        "store.deployments.service_webhook_supported",
        "",
    },
    service_webhook_url = { "store.deployments.service_webhook_url", "" },
    services_label = { "store.service_shared_2.services_label", "" },
    settings_tab = { "store.settings.settings_tab", "" },
    shared_database_edit_env = {
        "store.databases.shared_database_edit_env",
        "",
    },
    shared_database_edit_id = {
        "store.databases.shared_database_edit_id",
        "",
    },
    shared_database_edit_limit = {
        "store.databases.shared_database_edit_limit",
        "",
    },
    shared_database_edit_name = {
        "store.edit_shared_database.shared_database_edit_name",
        "",
    },
    shared_database_edit_timeout = {
        "store.databases.shared_database_edit_timeout",
        "",
    },
    shared_database_url = { "store.databases.shared_database_url", "" },
    shared_database_url_short = {
        "store.databases.shared_database_url_short",
        "",
    },
    status_line = { "store.login.status_line", "" },
    update_app_apply_hint = { "store.updates.update_app_apply_hint", "" },
    update_app_can_update = {
        "store.updates_shared.update_app_can_update",
        "false",
    },
    update_app_current_version = {
        "store.updates.update_app_current_version",
        "",
    },
    update_app_is_available = {
        "store.updates_shared.update_app_is_available",
        "false",
    },
    update_app_latest_version = {
        "store.updates_shared.update_app_latest_version",
        "",
    },
    update_app_manual_command = {
        "store.updates_shared.update_app_manual_command",
        "",
    },
    update_app_message = { "store.updates_shared.update_app_message", "" },
    update_app_percent = { "store.updates_shared.update_app_percent", "0" },
    update_app_running = {
        "store.updates_shared.update_app_running",
        "false",
    },
    update_checked_at_label = { "store.updates.update_checked_at_label", "" },
    update_current_version = { "store.updates.update_current_version", "" },
    update_install_command = { "store.updates.update_install_command", "" },
    update_is_available = {
        "store.updates_shared_2.update_is_available",
        "false",
    },
    update_is_helper_available = {
        "store.updates.update_is_helper_available",
        "false",
    },
    update_latest_version = { "store.updates.update_latest_version", "" },
    update_message = { "store.updates.update_message", "" },
    update_progress_message = { "store.updates.update_progress_message", "" },
    update_release_url = { "store.updates.update_release_url", "" },
    volumes_adopt_open = { "store.volumes.volumes_adopt_open", "false" },
    volumes_adopt_service_options = {
        "store.adopt_volume.volumes_adopt_service_options",
        "",
    },
    volumes_adopt_title = { "store.adopt_volume.volumes_adopt_title", "" },
    volumes_count = { "store.volumes.volumes_count", "…" },
    volumes_rows = { "store.volumes.volumes_rows", "[]" },
    warm_targets = { "store.maintenance.warm_targets", "[]" },
    warm_targets_empty = { "store.maintenance.warm_targets_empty", "true" },
    weekdays = { "store.job_form_shared.weekdays", "" },
}

-- sessão e seleção: o .gv das janelas lê a chave crua, o Luau a do store
local DUPLOS = {
    api_url = "store.api.api_url",
    api_token = "store.credential.api_token",
    selected_service = "store.selection_service.selected_service",
    selected_project_id = "store.selection_project.selected_project_id",
    selected_job = "store.selection_job.selected_job",
}

local M = {}

local function adapta(tela)
    local proxy = {}
    function proxy:set(chave, valor)
        if DUPLOS[chave] then
            tela:set(DUPLOS[chave], valor)
        end
        local campo = CAMPOS[chave]
        tela:set(if campo then campo[1] else chave, valor)
    end
    function proxy:get(chave)
        if DUPLOS[chave] then
            return tela:get(DUPLOS[chave]) or tela:get(chave)
        end
        local campo = CAMPOS[chave]
        if not campo then
            return tela:get(chave)
        end
        local valor = tela:get(campo[1])
        if valor == nil then
            return campo[2]
        end
        return valor
    end
    -- `missing()` não roda os computed; um campo de store tem padrão
    -- declarado, então não pode faltar.
    function proxy:missing(...)
        local faltando = {}
        for _, nome in tela:missing(...) do
            if
                not CAMPOS[nome]
                and not DUPLOS[nome]
                and string.sub(nome, 1, 6) ~= "store."
            then
                table.insert(faltando, nome)
            end
        end
        return faltando
    end
    return setmetatable(proxy, {
        __index = function(_, nome)
            return function(_, ...)
                return tela[nome](tela, ...)
            end
        end,
    })
end

--- o nome é um campo de store?
function M.e_campo(nome)
    return CAMPOS[nome] ~= nil or DUPLOS[nome] ~= nil
end

--- envolve o `component` do runner
function M.wrap(component)
    return function(caminho, semente, ...)
        local traduzida = nil
        if semente then
            traduzida = {}
            for chave, valor in semente do
                local campo = CAMPOS[chave]
                traduzida[if campo then campo[1] else chave] = valor
                if DUPLOS[chave] then
                    traduzida[DUPLOS[chave]] = valor
                end
            end
        end
        return adapta(component(caminho, traduzida, ...))
    end
end

return M
