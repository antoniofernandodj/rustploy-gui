--!strict
-- GERADO POR `glacier check --tipos` — não edite à mão: a próxima geração
-- apaga.
--
-- O `ctx` é injetado pelo motor; este arquivo é o que o editor sabe sobre
-- ele. Cada chave vem de um `props { prop(type = …) }` ou de um
-- `state { … }` dos `.gv` da árvore.
-- Contrato fechado: sem a reserva `[string]: any`, chave que o scanner
-- não conheceu é erro do luau-lsp.
declare ctx: {
    -- props declaradas (`props { prop(type = …) }`)
    accent: boolean,
    action_message: string,
    api_token: string,
    api_url: string,
    branch: string,
    button_label: string,
    can_delete: boolean,
    caption: string,
    checks: string,
    choices: { [any]: any },
    color: string,
    container_extra: string,
    container_id: string,
    container_id_full: string,
    container_name: string,
    container_name_full: string,
    count: number,
    cpu: string,
    current: string,
    databases: { [any]: any },
    databases_count: number,
    default_database: string,
    default_db_name: string,
    default_user: string,
    description: string,
    description_popover_key: string,
    description_truncated: boolean,
    description_whole: string,
    detail: string,
    domains: string,
    domains_count: number,
    enabled: boolean,
    encrypt_default: boolean,
    filler: boolean,
    flag: string,
    from_project_id: string,
    from_secret: boolean,
    from_server_id: string,
    from_service_id: string,
    grouped: boolean,
    has_access: boolean,
    has_content: boolean,
    has_pending: boolean,
    has_recurrence: boolean,
    has_resource: boolean,
    has_warm: boolean,
    has_webhook: boolean,
    id: string,
    in_environment: boolean,
    is_warm: boolean,
    is_wide: boolean,
    job_id: string,
    kind: string,
    kind_label: string,
    label: string,
    last_run_id: string,
    last_run_kind: string,
    last_run_label: string,
    locked: boolean,
    logo: string,
    logo_kind: string,
    mem: string,
    mode: string,
    name: string,
    name_hint: string,
    next_run_at: string,
    note: string,
    owner: string,
    part: string,
    port: string,
    problem: string,
    project_id: string,
    providers: { [any]: any },
    providers_count: number,
    public_base: string,
    recurrence: string,
    removable: boolean,
    rev: number,
    reveal_label: string,
    revision: string,
    row: { [any]: any },
    rows: { [any]: any },
    rule_number: string,
    run_args: string,
    running: boolean,
    saved: { [any]: any },
    saved_branch: string,
    saved_email: string,
    saved_enabled: boolean,
    saved_env: string,
    saved_hours: string,
    saved_keep: string,
    saved_keep_last: string,
    saved_kind: string,
    saved_limit: string,
    saved_mode: string,
    saved_provider_id: string,
    saved_registry_domain: string,
    saved_remote: string,
    saved_stop: boolean,
    saved_time: string,
    saved_timeout: string,
    saved_weekday: string,
    scope: string,
    secret: string,
    server: boolean,
    server_message: string,
    servers_count: number,
    service_id: string,
    service_name: string,
    service_spec: { [any]: any },
    session: string,
    source_kind: string,
    spec: { [any]: any },
    stamp: string,
    status_color: string,
    status_label: string,
    subtitle: string,
    suggestions: { [any]: any },
    suggestions_count: number,
    target: string,
    target_id: string,
    tcp_ports: { [any]: any },
    tcp_ports_count: number,
    title: string,
    tree: boolean,
    trigger_service_id: string,
    url: string,
    value: string,
    var_hint: string,
    var_label: string,
    var_number: string,
    warm_checked: boolean,
    warm_color: string,
    warm_kind: string,
    warm_label: string,
    warm_locked: boolean,
    warm_locked_reason: string,
    warm_present: boolean,
    warm_reason: string,
    webhook: string,
    webhook_shown: string,
    whole: boolean,
    -- lidas no markup, escritas por caminho nenhum que o scanner visse
    __locale: any,
    t: any,
}

-- 145 chave(s) em 143 vista(s) pelo scanner da árvore.

-- ── ViewModels ──────────────────────────────────────────────────────────────
-- O `vm` de cada `.vm.luau`: anote o parâmetro (`function(vm: NomeVm)`). Campo
-- de `store` é só leitura (grava-se pelo `Stores.x.set`), e lista ou objeto de
-- store chega ao `vm` como o JSON em texto. Prop sem `type =` é `any`.

-- components/accept_links_toggle/accept_links_toggle.vm.luau
export type ComponentsAcceptLinksToggleVm = {
    switched: boolean,
    props: {
        owner: string,
        server: boolean,
        caption: string,
    },
    reset: (self: ComponentsAcceptLinksToggleVm, ...string) -> (),
    valid: (self: ComponentsAcceptLinksToggleVm, ...string) -> boolean,
}

-- components/add_env_form/add_env_form.vm.luau
export type ComponentsAddEnvFormVm = {
    env_key: string,
    env_value: string,
    from_secret: boolean,
    key_failure: string,
    job_env_secret_options: string,
    project_env_secret_options: string,
    project_secrets: string,
    service_env_secret_options: string,
    props: {
        scope: string,
        owner: string,
    },
    reset: (self: ComponentsAddEnvFormVm, ...string) -> (),
    valid: (self: ComponentsAddEnvFormVm, ...string) -> boolean,
}

-- components/add_secret_form/add_secret_form.vm.luau
export type ComponentsAddSecretFormVm = {
    name_failure: string,
    secret_name: string,
    secret_value: string,
    value_failure: string,
    props: {
        scope: string,
        owner: string,
    },
    reset: (self: ComponentsAddSecretFormVm, ...string) -> (),
    valid: (self: ComponentsAddSecretFormVm, ...string) -> boolean,
}

-- components/dotenv_editor/dotenv_editor.vm.luau
export type ComponentsDotenvEditorVm = {
    typed: string,
    props: {
        scope: string,
        owner: string,
        server: string,
        revision: string,
    },
    reset: (self: ComponentsDotenvEditorVm, ...string) -> (),
    valid: (self: ComponentsDotenvEditorVm, ...string) -> boolean,
}

-- components/env_row/env_row.vm.luau
export type ComponentsEnvRowVm = {
    key: string,
    secret: string,
    use_secret: boolean,
    value: string,
    job_env_secret_options: string,
    project_env_secret_options: string,
    service_env_secret_options: string,
    dirty: unknown,
    props: {
        scope: string,
        row: { [string]: any },
    },
    reset: (self: ComponentsEnvRowVm, ...string) -> (),
    valid: (self: ComponentsEnvRowVm, ...string) -> boolean,
}

-- components/export_actions/export_actions.vm.luau
export type ComponentsExportActionsVm = {
    include_values: boolean,
    yaml_preview: string,
    export_error: string,
    export_message: string,
    props: {
        rows: { any },
        service_id: string,
    },
    reset: (self: ComponentsExportActionsVm, ...string) -> (),
    valid: (self: ComponentsExportActionsVm, ...string) -> boolean,
}

-- components/filter_flag/filter_flag.vm.luau
export type ComponentsFilterFlagVm = {
    flag_on: boolean,
    props: {
        flag: string,
        caption: string,
    },
    reset: (self: ComponentsFilterFlagVm, ...string) -> (),
    valid: (self: ComponentsFilterFlagVm, ...string) -> boolean,
}

-- components/infra_move_picker/infra_move_picker.vm.luau
export type ComponentsInfraMovePickerVm = {
    choice: string,
    infra_candidate_options: string,
    props: {
        session: string,
    },
    reset: (self: ComponentsInfraMovePickerVm, ...string) -> (),
    valid: (self: ComponentsInfraMovePickerVm, ...string) -> boolean,
}

-- components/job_card/job_card.vm.luau
export type ComponentsJobCardVm = {
    props: {
        filler: boolean,
        id: string,
        name: string,
        description: string,
        description_whole: string,
        description_truncated: boolean,
        description_popover_key: string,
        owner: string,
        recurrence: string,
        has_recurrence: boolean,
        next_run_at: string,
        enabled: boolean,
        running: boolean,
        last_run_id: string,
        last_run_label: string,
        last_run_kind: string,
        warm_label: string,
        warm_kind: string,
        warm_reason: string,
        is_warm: boolean,
    },
    reset: (self: ComponentsJobCardVm, ...string) -> (),
    valid: (self: ComponentsJobCardVm, ...string) -> boolean,
}

-- components/job_description/job_description.vm.luau
export type ComponentsJobDescriptionVm = {
    typed: string,
    props: {
        owner: string,
        server: string,
        revision: string,
    },
    reset: (self: ComponentsJobDescriptionVm, ...string) -> (),
    valid: (self: ComponentsJobDescriptionVm, ...string) -> boolean,
}

-- components/job_env_panel/job_env_panel.vm.luau
export type ComponentsJobEnvPanelVm = {
    header_revision: string,
    job_env: string,
    job_env_count: string,
    job_env_text: string,
    job_env_text_open: boolean,
    job_secrets: string,
    job_secrets_count: string,
    selected_job: string,
    props: {},
    reset: (self: ComponentsJobEnvPanelVm, ...string) -> (),
    valid: (self: ComponentsJobEnvPanelVm, ...string) -> boolean,
}

-- components/job_form/job_form.vm.luau
export type ComponentsJobFormVm = {
    busy_save: boolean,
    compose: string,
    compose_path: string,
    failure: string,
    git_branch: string,
    git_branches: { [any]: any },
    git_busy: boolean,
    git_message: string,
    git_provider_id: string,
    git_providers: { [any]: any },
    git_repo: string,
    git_repos: { [any]: any },
    hours: string,
    main_service: string,
    new_name: string,
    schedule_kind: string,
    source_kind: string,
    status_text: string,
    summary: string,
    time: string,
    weekday: string,
    new_job_env_count: string,
    new_job_env_rows: string,
    new_job_env_stamp: string,
    weekdays: string,
    props: {
        mode: string,
        job_id: string,
        session: number,
        project_id: string,
        trigger_service_id: string,
        api_url: string,
        api_token: string,
    },
    reset: (self: ComponentsJobFormVm, ...string) -> (),
    valid: (self: ComponentsJobFormVm, ...string) -> boolean,
}

-- components/list_filter/list_filter.vm.luau
export type ComponentsListFilterVm = {
    query: string,
    props: {},
    reset: (self: ComponentsListFilterVm, ...string) -> (),
    valid: (self: ComponentsListFilterVm, ...string) -> boolean,
}

-- components/manual_command/manual_command.vm.luau
export type ComponentsManualCommandVm = {
    command_text: string,
    props: {
        value: string,
    },
    reset: (self: ComponentsManualCommandVm, ...string) -> (),
    valid: (self: ComponentsManualCommandVm, ...string) -> boolean,
}

-- components/move_target_picker/move_target_picker.vm.luau
export type ComponentsMoveTargetPickerVm = {
    chosen: string,
    project_service_options: string,
    props: {
        owner: string,
    },
    reset: (self: ComponentsMoveTargetPickerVm, ...string) -> (),
    valid: (self: ComponentsMoveTargetPickerVm, ...string) -> boolean,
}

-- components/new_job_env_add/new_job_env_add.vm.luau
export type ComponentsNewJobEnvAddVm = {
    env_key: string,
    env_value: string,
    from_secret: boolean,
    new_job_env_secret_options: string,
    props: {},
    reset: (self: ComponentsNewJobEnvAddVm, ...string) -> (),
    valid: (self: ComponentsNewJobEnvAddVm, ...string) -> boolean,
}

-- components/new_job_env_row/new_job_env_row.vm.luau
export type ComponentsNewJobEnvRowVm = {
    position: number,
    typed_key: string,
    typed_value: string,
    props: {
        var_number: string,
        secret: string,
        from_secret: boolean,
        stamp: string,
    },
    reset: (self: ComponentsNewJobEnvRowVm, ...string) -> (),
    valid: (self: ComponentsNewJobEnvRowVm, ...string) -> boolean,
}

-- components/project_description/project_description.vm.luau
export type ComponentsProjectDescriptionVm = {
    typed: string,
    props: {
        owner: string,
        server: string,
        revision: string,
    },
    reset: (self: ComponentsProjectDescriptionVm, ...string) -> (),
    valid: (self: ComponentsProjectDescriptionVm, ...string) -> boolean,
}

-- components/prune_bar/prune_bar.vm.luau
export type ComponentsPruneBarVm = {
    all_unused: boolean,
    props: {
        kind: string,
        caption: string,
    },
    reset: (self: ComponentsPruneBarVm, ...string) -> (),
    valid: (self: ComponentsPruneBarVm, ...string) -> boolean,
}

-- components/registry_token_steps/registry_token_steps.vm.luau
export type ComponentsRegistryTokenStepsVm = {
    access_scope: string,
    login_line: string,
    title_failure: string,
    token_title: string,
    new_registry_token_busy: boolean,
    new_registry_token_error: string,
    new_registry_token_message: string,
    new_registry_token_scopes: string,
    new_registry_token_step: string,
    props: {},
    reset: (self: ComponentsRegistryTokenStepsVm, ...string) -> (),
    valid: (self: ComponentsRegistryTokenStepsVm, ...string) -> boolean,
}

-- components/remote_env_import/remote_env_import.vm.luau
export type ComponentsRemoteEnvImportVm = {
    destination_project_id: string,
    destination_projects: { [any]: any },
    destination_service_id: string,
    destination_services: { [any]: any },
    no_servers: boolean,
    open: boolean,
    plan_title: string,
    problem: string,
    projects: { [any]: any },
    replace: boolean,
    result: { [any]: any },
    secrets: { [any]: any },
    secrets_empty: boolean,
    server_id: string,
    servers: { [any]: any },
    services: { [any]: any },
    source_label: string,
    source_project_id: string,
    source_service_id: string,
    step: string,
    variables: { [any]: any },
    variables_empty: boolean,
    props: {
        scope: string,
        project_id: string,
        service_id: string,
        from_server_id: string,
        from_project_id: string,
        from_service_id: string,
    },
    reset: (self: ComponentsRemoteEnvImportVm, ...string) -> (),
    valid: (self: ComponentsRemoteEnvImportVm, ...string) -> boolean,
}

-- components/running_card/running_card.vm.luau
export type ComponentsRunningCardVm = {
    props: {
        filler: boolean,
        id: string,
        name: string,
        port: string,
        status_label: string,
        status_color: string,
        kind_label: string,
        branch: string,
        detail: string,
        domains: string,
        cpu: string,
        mem: string,
        checks: string,
        has_webhook: boolean,
        webhook: string,
        webhook_shown: string,
        reveal_label: string,
        has_warm: boolean,
        warm_label: string,
        warm_color: string,
    },
    reset: (self: ComponentsRunningCardVm, ...string) -> (),
    valid: (self: ComponentsRunningCardVm, ...string) -> boolean,
}

-- components/secret_name/secret_name.vm.luau
export type ComponentsSecretNameVm = {
    owner_scope: string,
    saved_name: string,
    typed: string,
    props: {
        scope: string,
        secret: string,
        revision: string,
    },
    reset: (self: ComponentsSecretNameVm, ...string) -> (),
    valid: (self: ComponentsSecretNameVm, ...string) -> boolean,
}

-- components/service_card/service_card.vm.luau
export type ComponentsServiceCardVm = {
    props: {
        id: string,
        name: string,
        description: string,
        description_whole: string,
        description_truncated: boolean,
        description_popover_key: string,
        port: string,
        status_color: string,
        status_label: string,
        has_warm: boolean,
        has_pending: boolean,
        warm_label: string,
        warm_color: string,
        warm_reason: string,
        cpu: string,
        mem: string,
        filler: boolean,
        can_delete: boolean,
        container_name: string,
        container_id: string,
        container_name_full: string,
        container_id_full: string,
        container_extra: string,
    },
    reset: (self: ComponentsServiceCardVm, ...string) -> (),
    valid: (self: ComponentsServiceCardVm, ...string) -> boolean,
}

-- components/service_description/service_description.vm.luau
export type ComponentsServiceDescriptionVm = {
    typed: string,
    props: {
        owner: string,
        server: string,
        revision: string,
    },
    reset: (self: ComponentsServiceDescriptionVm, ...string) -> (),
    valid: (self: ComponentsServiceDescriptionVm, ...string) -> boolean,
}

-- components/table_link/table_link.vm.luau
export type ComponentsTableLinkVm = {
    props: {
        kind: string,
        id: string,
        label: string,
    },
    reset: (self: ComponentsTableLinkVm, ...string) -> (),
    valid: (self: ComponentsTableLinkVm, ...string) -> boolean,
}

-- components/template_search/template_search.vm.luau
export type ComponentsTemplateSearchVm = {
    term: string,
    props: {},
    reset: (self: ComponentsTemplateSearchVm, ...string) -> (),
    valid: (self: ComponentsTemplateSearchVm, ...string) -> boolean,
}

-- components/warm_toggle/warm_toggle.vm.luau
export type ComponentsWarmToggleVm = {
    switched: boolean,
    props: {
        owner: string,
        server: boolean,
        caption: string,
        locked: boolean,
    },
    reset: (self: ComponentsWarmToggleVm, ...string) -> (),
    valid: (self: ComponentsWarmToggleVm, ...string) -> boolean,
}

-- components/webhook_url/webhook_url.vm.luau
export type ComponentsWebhookUrlVm = {
    shown: string,
    props: {
        url: string,
    },
    reset: (self: ComponentsWebhookUrlVm, ...string) -> (),
    valid: (self: ComponentsWebhookUrlVm, ...string) -> boolean,
}

-- home/adopt_volume/adopt_volume.vm.luau
export type HomeAdoptVolumeVm = {
    service: string,
    target: string,
    volumes_adopt_service_options: string,
    volumes_adopt_title: string,
    props: {
        session: number,
    },
    reset: (self: HomeAdoptVolumeVm, ...string) -> (),
    valid: (self: HomeAdoptVolumeVm, ...string) -> boolean,
}

-- home/deploy_engine/executando/executando.vm.luau
export type HomeDeployEngineExecutandoVm = {
    data_loading: boolean,
    deploy_engine_active: string,
    deploy_engine_active_count: string,
    deploy_engine_detail_open: boolean,
    deploy_engine_detail_rows: string,
    deploy_engine_detail_steps: string,
    deploy_engine_detail_title: string,
    props: {},
    reset: (self: HomeDeployEngineExecutandoVm, ...string) -> (),
    valid: (self: HomeDeployEngineExecutandoVm, ...string) -> boolean,
}

-- home/deploy_engine/fila/fila.vm.luau
export type HomeDeployEngineFilaVm = {
    deploy_engine_paused: boolean,
    deploy_engine_queued: string,
    deploy_engine_queued_count: string,
    props: {},
    reset: (self: HomeDeployEngineFilaVm, ...string) -> (),
    valid: (self: HomeDeployEngineFilaVm, ...string) -> boolean,
}

-- home/deploy_engine/historico/historico.vm.luau
export type HomeDeployEngineHistoricoVm = {
    deploy_engine_recent: string,
    deploy_engine_recent_count: string,
    deploy_engine_recent_sort: string,
    deployments_sort: string,
    host_ports_sort: string,
    ingress_sort: string,
    monitoring_sort: string,
    registry_repos_sort: string,
    registry_tags_sort: string,
    runtime_containers_sort: string,
    runtime_images_sort: string,
    runtime_networks_sort: string,
    runtime_volumes_sort: string,
    props: {},
    reset: (self: HomeDeployEngineHistoricoVm, ...string) -> (),
    valid: (self: HomeDeployEngineHistoricoVm, ...string) -> boolean,
}

-- home/deploy_engine/deploy_engine.vm.luau
export type HomeDeployEngineVm = {
    deploy_engine_active_count: string,
    deploy_engine_failed_24h: string,
    deploy_engine_queued_count: string,
    deploy_engine_recent_count: string,
    deploy_engine_success_24h: string,
    deploy_engine_tab: string,
    deploy_engine_total_24h: string,
    deploy_engine_uptime: string,
    props: {},
    reset: (self: HomeDeployEngineVm, ...string) -> (),
    valid: (self: HomeDeployEngineVm, ...string) -> boolean,
}

-- home/desktop/start_menu/start_menu.vm.luau
export type HomeDesktopStartMenuVm = {
    connected_server: string,
    daemon_version: string,
    desktop_apps: string,
    desktop_items: string,
    desktop_last_backup: string,
    desktop_next_job: string,
    desktop_notification_total: number,
    desktop_notifications: string,
    desktop_search: string,
    desktop_search_is_empty: boolean,
    desktop_search_results: string,
    desktop_server_clock: string,
    desktop_sort_mode: string,
    desktop_start_menu: string,
    desktop_system_apps: string,
    desktop_unread_count: number,
    desktop_widget_deploys: boolean,
    desktop_widget_server: boolean,
    desktop_window_seq: string,
    desktop_windows: string,
    host_cpu: string,
    host_cpu_percent: number,
    host_disk: string,
    host_disk_percent: number,
    host_load: string,
    host_memory: string,
    host_memory_percent: number,
    monitoring: string,
    service_spec: string,
    shell_component: string,
    shell_error_message: string,
    shell_is_ready: boolean,
    update_is_available: boolean,
    props: {},
    reset: (self: HomeDesktopStartMenuVm, ...string) -> (),
    valid: (self: HomeDesktopStartMenuVm, ...string) -> boolean,
}

-- home/desktop/desktop.vm.luau
export type HomeDesktopVm = {
    connected_server: string,
    daemon_version: string,
    deploy_engine_active_count: string,
    deploy_engine_failed_24h: string,
    deploy_engine_success_24h: string,
    deploy_engine_tab: string,
    deploy_engine_total_24h: string,
    deploy_engine_uptime: string,
    desktop_apps: string,
    desktop_items: string,
    desktop_last_backup: string,
    desktop_next_job: string,
    desktop_notification_total: number,
    desktop_notifications: string,
    desktop_search: string,
    desktop_search_is_empty: boolean,
    desktop_search_results: string,
    desktop_server_clock: string,
    desktop_sort_mode: string,
    desktop_start_menu: string,
    desktop_system_apps: string,
    desktop_unread_count: number,
    desktop_widget_deploys: boolean,
    desktop_widget_server: boolean,
    desktop_window_seq: string,
    desktop_windows: string,
    host_cpu: string,
    host_cpu_percent: number,
    host_disk: string,
    host_disk_percent: number,
    host_load: string,
    host_memory: string,
    host_memory_percent: number,
    monitoring: string,
    service_spec: string,
    shell_component: string,
    shell_error_message: string,
    shell_is_ready: boolean,
    state_git_ahead_behind_label: string,
    state_git_alert_message: string,
    state_git_audit: string,
    state_git_audit_count: number,
    state_git_form_branch: string,
    state_git_form_mode: string,
    state_git_form_provider_id: string,
    state_git_form_remote: string,
    state_git_git_missing: boolean,
    state_git_has_rejected: boolean,
    state_git_is_configured: boolean,
    state_git_is_enabled: boolean,
    state_git_is_paused: boolean,
    state_git_is_sync: boolean,
    state_git_last_commit_label: string,
    state_git_last_error: string,
    state_git_last_fetch_label: string,
    state_git_last_push_label: string,
    state_git_message: string,
    state_git_mode: string,
    state_git_paused_reason: string,
    state_git_recovery_missing: boolean,
    state_git_rejected_label: string,
    state_git_rejected_reason: string,
    state_git_removed: string,
    state_git_removed_count: number,
    update_is_available: boolean,
    props: {},
    reset: (self: HomeDesktopVm, ...string) -> (),
    valid: (self: HomeDesktopVm, ...string) -> boolean,
}

-- home/desktop/widgets.vm.luau
export type HomeDesktopWidgetsVm = {
    desktop_apps: string,
    desktop_items: string,
    desktop_last_backup: string,
    desktop_next_job: string,
    desktop_notification_total: number,
    desktop_notifications: string,
    desktop_search: string,
    desktop_search_is_empty: boolean,
    desktop_search_results: string,
    desktop_server_clock: string,
    desktop_sort_mode: string,
    desktop_start_menu: string,
    desktop_system_apps: string,
    desktop_unread_count: number,
    desktop_widget_deploys: boolean,
    desktop_widget_server: boolean,
    desktop_window_seq: string,
    desktop_windows: string,
    props: {},
    reset: (self: HomeDesktopWidgetsVm, ...string) -> (),
    valid: (self: HomeDesktopWidgetsVm, ...string) -> boolean,
}

-- home/infra/infra.vm.luau
export type HomeInfraVm = {
    infra_broker_rows: string,
    infra_database_rows: string,
    infra_empty: string,
    infra_has_broker: string,
    infra_has_candidates: string,
    infra_has_database: string,
    infra_has_storage: string,
    infra_move_session: string,
    infra_plan_blockers: string,
    infra_plan_changes: string,
    infra_plan_open: boolean,
    infra_plan_unchanged: string,
    infra_storage_rows: string,
    props: {},
    reset: (self: HomeInfraVm, ...string) -> (),
    valid: (self: HomeInfraVm, ...string) -> boolean,
}

-- home/ingress/ingress.vm.luau
export type HomeIngressVm = {
    editor_session: number,
    custom_routes: string,
    custom_routes_count: string,
    data_loading: boolean,
    deploy_engine_recent_sort: string,
    deployments_sort: string,
    host_ports: string,
    host_ports_count: string,
    host_ports_sort: string,
    ingress: string,
    ingress_count: string,
    ingress_sort: string,
    ingress_tab: string,
    monitoring_sort: string,
    registry_repos_sort: string,
    registry_tags_sort: string,
    route_editor_open: boolean,
    runtime_containers_sort: string,
    runtime_images_sort: string,
    runtime_networks_sort: string,
    runtime_volumes_sort: string,
    props: {},
    reset: (self: HomeIngressVm, ...string) -> (),
    valid: (self: HomeIngressVm, ...string) -> boolean,
}

-- home/monitoring/monitoring.vm.luau
export type HomeMonitoringVm = {
    data_loading: boolean,
    deploy_engine_recent_sort: string,
    deployments_sort: string,
    host_cpu: string,
    host_cpu_percent: number,
    host_disk: string,
    host_disk_percent: number,
    host_load: string,
    host_memory: string,
    host_memory_percent: number,
    host_ports_sort: string,
    ingress_sort: string,
    monitoring: string,
    monitoring_sort: string,
    registry_repos_sort: string,
    registry_tags_sort: string,
    runtime_containers_sort: string,
    runtime_images_sort: string,
    runtime_networks_sort: string,
    runtime_volumes_sort: string,
    props: {},
    reset: (self: HomeMonitoringVm, ...string) -> (),
    valid: (self: HomeMonitoringVm, ...string) -> boolean,
}

-- home/route_editor/route_editor.vm.luau
export type HomeRouteEditorVm = {
    auth_on: boolean,
    auth_password: string,
    auth_user: string,
    domain_name: string,
    editor_mode: string,
    owner_project: string,
    permanent: boolean,
    redirect_to: string,
    route_id: string,
    use_tls: boolean,
    route_editor_error: string,
    route_editor_title: string,
    route_form_rules: string,
    route_project_options: string,
    route_rules_stamp: number,
    props: {
        session: number,
    },
    reset: (self: HomeRouteEditorVm, ...string) -> (),
    valid: (self: HomeRouteEditorVm, ...string) -> boolean,
}

-- home/route_rule/route_rule.vm.luau
export type HomeRouteRuleVm = {
    row_number: string,
    rule_path: string,
    rule_port: string,
    rule_service: string,
    rule_strip: boolean,
    route_service_options: string,
    props: {
        rule_number: string,
        stamp: number,
        removable: boolean,
    },
    reset: (self: HomeRouteRuleVm, ...string) -> (),
    valid: (self: HomeRouteRuleVm, ...string) -> boolean,
}

-- home/running/running.vm.luau
export type HomeRunningVm = {
    running: string,
    running_count: string,
    props: {},
    reset: (self: HomeRunningVm, ...string) -> (),
    valid: (self: HomeRunningVm, ...string) -> boolean,
}

-- home/runtime/containers/containers.vm.luau
export type HomeRuntimeContainersVm = {
    runtime_containers: string,
    data_loading: boolean,
    deploy_engine_recent_sort: string,
    deployments_sort: string,
    host_ports_sort: string,
    ingress_sort: string,
    monitoring_sort: string,
    registry_repos_sort: string,
    registry_tags_sort: string,
    runtime_containers_count: string,
    runtime_containers_sort: string,
    runtime_images_sort: string,
    runtime_message: string,
    runtime_networks_sort: string,
    runtime_volumes_sort: string,
    props: {
        rev: number,
    },
    reset: (self: HomeRuntimeContainersVm, ...string) -> (),
    valid: (self: HomeRuntimeContainersVm, ...string) -> boolean,
}

-- home/runtime/images/images.vm.luau
export type HomeRuntimeImagesVm = {
    runtime_images: string,
    data_loading: boolean,
    deploy_engine_recent_sort: string,
    deployments_sort: string,
    host_ports_sort: string,
    ingress_sort: string,
    monitoring_sort: string,
    registry_repos_sort: string,
    registry_tags_sort: string,
    runtime_containers_sort: string,
    runtime_images_count: string,
    runtime_images_sort: string,
    runtime_message: string,
    runtime_networks_sort: string,
    runtime_volumes_sort: string,
    props: {
        rev: number,
    },
    reset: (self: HomeRuntimeImagesVm, ...string) -> (),
    valid: (self: HomeRuntimeImagesVm, ...string) -> boolean,
}

-- home/runtime/networks/networks.vm.luau
export type HomeRuntimeNetworksVm = {
    runtime_networks: string,
    data_loading: boolean,
    deploy_engine_recent_sort: string,
    deployments_sort: string,
    host_ports_sort: string,
    ingress_sort: string,
    monitoring_sort: string,
    registry_repos_sort: string,
    registry_tags_sort: string,
    runtime_containers_sort: string,
    runtime_images_sort: string,
    runtime_message: string,
    runtime_networks_count: string,
    runtime_networks_sort: string,
    runtime_volumes_sort: string,
    props: {
        rev: number,
    },
    reset: (self: HomeRuntimeNetworksVm, ...string) -> (),
    valid: (self: HomeRuntimeNetworksVm, ...string) -> boolean,
}

-- home/runtime/registry/registry.vm.luau
export type HomeRuntimeRegistryVm = {
    message: string,
    selected_repo: string,
    tags: { [any]: any },
    tags_count: number,
    tags_loading: boolean,
    data_loading: boolean,
    deploy_engine_recent_sort: string,
    deployments_sort: string,
    host_ports_sort: string,
    ingress_sort: string,
    monitoring_sort: string,
    registry_host: string,
    registry_repos: string,
    registry_repos_count: string,
    registry_repos_sort: string,
    registry_retention_saved_enabled: boolean,
    registry_retention_saved_keep_last: string,
    registry_status_enabled: boolean,
    registry_status_label: string,
    registry_storage_human: string,
    registry_tags_sort: string,
    registry_tokens: string,
    registry_tokens_count: string,
    runtime_containers_sort: string,
    runtime_images_sort: string,
    runtime_networks_sort: string,
    runtime_volumes_sort: string,
    props: {},
    reset: (self: HomeRuntimeRegistryVm, ...string) -> (),
    valid: (self: HomeRuntimeRegistryVm, ...string) -> boolean,
}

-- home/runtime/retention_form/retention_form.vm.luau
export type HomeRuntimeRetentionFormVm = {
    enabled: boolean,
    keep_last: string,
    props: {
        saved_enabled: boolean,
        saved_keep_last: string,
    },
    reset: (self: HomeRuntimeRetentionFormVm, ...string) -> (),
    valid: (self: HomeRuntimeRetentionFormVm, ...string) -> boolean,
}

-- home/runtime/runtime.vm.luau
export type HomeRuntimeVm = {
    runtime_containers_count: string,
    runtime_images_count: string,
    runtime_networks_count: string,
    runtime_tab: string,
    runtime_volumes_count: string,
    snap_rev: number,
    props: {},
    reset: (self: HomeRuntimeVm, ...string) -> (),
    valid: (self: HomeRuntimeVm, ...string) -> boolean,
}

-- home/runtime/volumes/volumes.vm.luau
export type HomeRuntimeVolumesVm = {
    runtime_volumes: string,
    data_loading: boolean,
    deploy_engine_recent_sort: string,
    deployments_sort: string,
    host_ports_sort: string,
    ingress_sort: string,
    monitoring_sort: string,
    registry_repos_sort: string,
    registry_tags_sort: string,
    runtime_containers_sort: string,
    runtime_images_sort: string,
    runtime_message: string,
    runtime_networks_sort: string,
    runtime_tab: string,
    runtime_volumes_count: string,
    runtime_volumes_sort: string,
    snap_rev: number,
    props: {
        rev: number,
    },
    reset: (self: HomeRuntimeVolumesVm, ...string) -> (),
    valid: (self: HomeRuntimeVolumesVm, ...string) -> boolean,
}

-- home/schedules/schedules.vm.luau
export type HomeSchedulesVm = {
    jobs_count: string,
    jobs_grid: string,
    props: {},
    reset: (self: HomeSchedulesVm, ...string) -> (),
    valid: (self: HomeSchedulesVm, ...string) -> boolean,
}

-- home/settings/backups/backups.vm.luau
export type HomeSettingsBackupsVm = {
    bucket: string,
    configured: boolean,
    endpoint: string,
    message: string,
    path_style: boolean,
    prefix: string,
    recovery_missing: boolean,
    region: string,
    s3_access_key: string,
    secret_key: string,
    secret_set: boolean,
    props: {},
    reset: (self: HomeSettingsBackupsVm, ...string) -> (),
    valid: (self: HomeSettingsBackupsVm, ...string) -> boolean,
}

-- home/settings/git/git.vm.luau
export type HomeSettingsGitVm = {
    base_url: string,
    client_id: string,
    client_secret: string,
    kind: string,
    message: string,
    mode: string,
    modes: { [any]: any },
    name: string,
    oauth_url: string,
    pat: string,
    is_github: unknown,
    redirect: unknown,
    props: {
        providers: { any },
        providers_count: number,
        public_base: string,
    },
    reset: (self: HomeSettingsGitVm, ...string) -> (),
    valid: (self: HomeSettingsGitVm, ...string) -> boolean,
}

-- home/settings/gitsync_form/gitsync_form.vm.luau
export type HomeSettingsGitsyncFormVm = {
    branch: string,
    mode: string,
    modes: { [any]: any },
    provider_id: string,
    remote: string,
    gitea_providers: string,
    state_git_ahead_behind_label: string,
    state_git_audit: string,
    state_git_audit_count: number,
    state_git_form_branch: string,
    state_git_form_mode: string,
    state_git_form_provider_id: string,
    state_git_form_remote: string,
    state_git_git_missing: boolean,
    state_git_has_rejected: boolean,
    state_git_is_configured: boolean,
    state_git_is_enabled: boolean,
    state_git_is_paused: boolean,
    state_git_is_sync: boolean,
    state_git_last_commit_label: string,
    state_git_last_error: string,
    state_git_last_fetch_label: string,
    state_git_last_push_label: string,
    state_git_message: string,
    state_git_mode: string,
    state_git_paused_reason: string,
    state_git_recovery_missing: boolean,
    state_git_rejected_label: string,
    state_git_rejected_reason: string,
    state_git_removed: string,
    state_git_removed_count: number,
    props: {
        saved_mode: string,
        saved_remote: string,
        saved_branch: string,
        saved_provider_id: string,
    },
    reset: (self: HomeSettingsGitsyncFormVm, ...string) -> (),
    valid: (self: HomeSettingsGitsyncFormVm, ...string) -> boolean,
}

-- home/settings/gitsync/gitsync.vm.luau
export type HomeSettingsGitsyncVm = {
    download_message: string,
    state_git_ahead_behind_label: string,
    state_git_audit: string,
    state_git_audit_count: number,
    state_git_form_branch: string,
    state_git_form_mode: string,
    state_git_form_provider_id: string,
    state_git_form_remote: string,
    state_git_git_missing: boolean,
    state_git_has_rejected: boolean,
    state_git_is_configured: boolean,
    state_git_is_enabled: boolean,
    state_git_is_paused: boolean,
    state_git_is_sync: boolean,
    state_git_last_commit_label: string,
    state_git_last_error: string,
    state_git_last_fetch_label: string,
    state_git_last_push_label: string,
    state_git_message: string,
    state_git_mode: string,
    state_git_paused_reason: string,
    state_git_recovery_missing: boolean,
    state_git_rejected_label: string,
    state_git_rejected_reason: string,
    state_git_removed: string,
    state_git_removed_count: number,
    props: {},
    reset: (self: HomeSettingsGitsyncVm, ...string) -> (),
    valid: (self: HomeSettingsGitsyncVm, ...string) -> boolean,
}

-- home/settings/language/language.vm.luau
export type HomeSettingsLanguageVm = {
    props: {},
    reset: (self: HomeSettingsLanguageVm, ...string) -> (),
    valid: (self: HomeSettingsLanguageVm, ...string) -> boolean,
}

-- home/settings/maintenance/maintenance.vm.luau
export type HomeSettingsMaintenanceVm = {
    build_cache: boolean,
    build_cache_older_than_hours: string,
    containers: boolean,
    enabled: boolean,
    hours: string,
    images: boolean,
    images_all: boolean,
    images_older_than_hours: string,
    kind: string,
    kinds: { [any]: any },
    message: string,
    networks: boolean,
    time: string,
    volumes: boolean,
    volumes_all: boolean,
    warm_after: boolean,
    weekday: string,
    runtime_cleanup_last_run_text: string,
    runtime_cleanup_next_run_label: string,
    runtime_cleanup_running: boolean,
    warm_targets: string,
    warm_targets_empty: boolean,
    weekdays: string,
    props: {
        saved: { [string]: any },
    },
    reset: (self: HomeSettingsMaintenanceVm, ...string) -> (),
    valid: (self: HomeSettingsMaintenanceVm, ...string) -> boolean,
}

-- home/settings/recover_form/recover_form.vm.luau
export type HomeSettingsRecoverFormVm = {
    branch: string,
    key: string,
    message: string,
    remote: string,
    token: string,
    props: {
        server_message: string,
    },
    reset: (self: HomeSettingsRecoverFormVm, ...string) -> (),
    valid: (self: HomeSettingsRecoverFormVm, ...string) -> boolean,
}

-- home/settings/recover/recover.vm.luau
export type HomeSettingsRecoverVm = {
    destination_error: string,
    message: string,
    phase: string,
    projects: number,
    services: { [any]: any },
    services_count: number,
    props: {
        rev: number,
    },
    reset: (self: HomeSettingsRecoverVm, ...string) -> (),
    valid: (self: HomeSettingsRecoverVm, ...string) -> boolean,
}

-- home/settings/recovery_file_form/recovery_file_form.vm.luau
export type HomeSettingsRecoveryFileFormVm = {
    branch: string,
    provider_id: string,
    remote: string,
    gitea_providers: string,
    recovery_key_generate_label: string,
    props: {
        saved_remote: string,
        saved_branch: string,
        saved_provider_id: string,
    },
    reset: (self: HomeSettingsRecoveryFileFormVm, ...string) -> (),
    valid: (self: HomeSettingsRecoveryFileFormVm, ...string) -> boolean,
}

-- home/settings/recoverykey/recoverykey.vm.luau
export type HomeSettingsRecoverykeyVm = {
    recovery_key_configured: boolean,
    recovery_key_generated: boolean,
    recovery_key_load_error: string,
    recovery_key_missing: boolean,
    recovery_key_private: string,
    recovery_key_public: string,
    recovery_key_saved_message: string,
    recovery_key_warn: boolean,
    recovery_key_warning: string,
    state_git_ahead_behind_label: string,
    state_git_audit: string,
    state_git_audit_count: number,
    state_git_form_branch: string,
    state_git_form_mode: string,
    state_git_form_provider_id: string,
    state_git_form_remote: string,
    state_git_git_missing: boolean,
    state_git_has_rejected: boolean,
    state_git_is_configured: boolean,
    state_git_is_enabled: boolean,
    state_git_is_paused: boolean,
    state_git_is_sync: boolean,
    state_git_last_commit_label: string,
    state_git_last_error: string,
    state_git_last_fetch_label: string,
    state_git_last_push_label: string,
    state_git_message: string,
    state_git_mode: string,
    state_git_paused_reason: string,
    state_git_recovery_missing: boolean,
    state_git_rejected_label: string,
    state_git_rejected_reason: string,
    state_git_removed: string,
    state_git_removed_count: number,
    props: {},
    reset: (self: HomeSettingsRecoverykeyVm, ...string) -> (),
    valid: (self: HomeSettingsRecoverykeyVm, ...string) -> boolean,
}

-- home/settings/servers/servers.vm.luau
export type HomeSettingsServersVm = {
    remote_access_key: string,
    rename_to: string,
    renaming: string,
    server_name: string,
    remote_servers_count: string,
    remote_servers_message: string,
    remote_servers_rows: string,
    props: {},
    reset: (self: HomeSettingsServersVm, ...string) -> (),
    valid: (self: HomeSettingsServersVm, ...string) -> boolean,
}

-- home/settings/updates/updates.vm.luau
export type HomeSettingsUpdatesVm = {
    update_app_apply_hint: string,
    update_app_can_update: boolean,
    update_app_current_version: string,
    update_app_is_available: boolean,
    update_app_latest_version: string,
    update_app_manual_command: string,
    update_app_message: string,
    update_app_percent: number,
    update_app_running: boolean,
    update_checked_at_label: string,
    update_current_version: string,
    update_install_command: string,
    update_is_available: boolean,
    update_is_helper_available: boolean,
    update_latest_version: string,
    update_message: string,
    update_progress_message: string,
    update_release_url: string,
    props: {},
    reset: (self: HomeSettingsUpdatesVm, ...string) -> (),
    valid: (self: HomeSettingsUpdatesVm, ...string) -> boolean,
}

-- home/settings/settings.vm.luau
export type HomeSettingsVm = {
    tabs: { [any]: any },
    gitea_count: string,
    gitea_providers: string,
    recover_rev: number,
    runtime_cleanup_form: string,
    server_settings_public_base: string,
    settings_tab: string,
    props: {},
    reset: (self: HomeSettingsVm, ...string) -> (),
    valid: (self: HomeSettingsVm, ...string) -> boolean,
}

-- home/settings/web_form/web_form.vm.luau
export type HomeSettingsWebFormVm = {
    email: string,
    message: string,
    registry_domain: string,
    props: {
        saved_email: string,
        saved_registry_domain: string,
    },
    reset: (self: HomeSettingsWebFormVm, ...string) -> (),
    valid: (self: HomeSettingsWebFormVm, ...string) -> boolean,
}

-- home/settings/web/web.vm.luau
export type HomeSettingsWebVm = {
    server_access_key_short: string,
    server_mcp_command: string,
    server_mcp_command_codex: string,
    server_mcp_command_gemini: string,
    server_settings_email: string,
    server_settings_public_base: string,
    server_settings_registry_domain: string,
    props: {},
    reset: (self: HomeSettingsWebVm, ...string) -> (),
    valid: (self: HomeSettingsWebVm, ...string) -> boolean,
}

-- home/volumes/volumes.vm.luau
export type HomeVolumesVm = {
    adopt_session: number,
    volumes_adopt_open: boolean,
    volumes_count: string,
    volumes_rows: string,
    props: {},
    reset: (self: HomeVolumesVm, ...string) -> (),
    valid: (self: HomeVolumesVm, ...string) -> boolean,
}

-- log_window/log_body/log_body.vm.luau
export type LogWindowLogBodyVm = {
    log_window_container_ids: string,
    log_window_count: number,
    log_window_has_more: boolean,
    log_window_logs_text: string,
    log_window_more_before: string,
    log_window_past: boolean,
    log_window_seed: string,
    log_window_service_id: string,
    log_window_stream_url: string,
    log_window_title: string,
    props: {},
    reset: (self: LogWindowLogBodyVm, ...string) -> (),
    valid: (self: LogWindowLogBodyVm, ...string) -> boolean,
}

-- login/login.vm.luau
export type LoginVm = {
    saved_servers: string,
    server_choice: string,
    show_token: boolean,
    target: string,
    target_host: string,
    target_port: string,
    token: string,
    token_error: string,
    access_key: string,
    error: string,
    status_line: string,
    update_app_can_update: boolean,
    update_app_is_available: boolean,
    update_app_latest_version: string,
    update_app_manual_command: string,
    update_app_message: string,
    update_app_percent: number,
    update_app_running: boolean,
    props: {},
    reset: (self: LoginVm, ...string) -> (),
    valid: (self: LoginVm, ...string) -> boolean,
}

-- main_window/body/body.component.gv
export type MainWindowBodyVm = {
    access_key: string,
    connected_server: string,
    daemon_version: string,
    error: string,
    screen: string,
    service_spec: string,
    shell_component: string,
    shell_error_message: string,
    shell_is_ready: boolean,
    status_line: string,
    tab: string,
    view: string,
    props: {},
    reset: (self: MainWindowBodyVm, ...string) -> (),
    valid: (self: MainWindowBodyVm, ...string) -> boolean,
}

-- mini_app_window/mini_app_window.vm.luau
export type MiniAppWindowVm = {
    api_url: string,
    connected_server: string,
    daemon_version: string,
    desktop_window_id: string,
    desktop_window_layout: string,
    desktop_window_target: string,
    desktop_window_title: string,
    desktop_window_view: string,
    screen: string,
    service_spec: string,
    shell_component: string,
    shell_error_message: string,
    shell_is_ready: boolean,
    tab: string,
    view: string,
    props: {},
    reset: (self: MiniAppWindowVm, ...string) -> (),
    valid: (self: MiniAppWindowVm, ...string) -> boolean,
}

-- new_job_window/new_job_wizard/new_job_wizard.vm.luau
export type NewJobWindowNewJobWizardVm = {
    project_id: string,
    project_name: string,
    service_id: string,
    service_name: string,
    services: string,
    step: string,
    api_token: string,
    api_url: string,
    new_job_preset_project_id: string,
    new_job_preset_project_name: string,
    new_job_preset_secret_options: string,
    new_job_preset_service_id: string,
    new_job_preset_service_name: string,
    new_job_projects: string,
    new_job_services: string,
    props: {},
    reset: (self: NewJobWindowNewJobWizardVm, ...string) -> (),
    valid: (self: NewJobWindowNewJobWizardVm, ...string) -> boolean,
}

-- new_service/app_form/app_form.vm.luau
export type NewServiceAppFormVm = {
    app_name: string,
    name: string,
    error_new_service_name: string,
    props: {
        kind: string,
    },
    reset: (self: NewServiceAppFormVm, ...string) -> (),
    valid: (self: NewServiceAppFormVm, ...string) -> boolean,
}

-- new_service/database_form/database_form.vm.luau
export type NewServiceDatabaseFormVm = {
    db_name: string,
    expose_external: boolean,
    name: string,
    password: string,
    root_password: string,
    use_replica: boolean,
    user: string,
    error_new_service_name: string,
    new_service_database_has_dbname: boolean,
    new_service_database_has_password: boolean,
    new_service_database_has_replica: boolean,
    new_service_database_has_rootpw: boolean,
    new_service_database_has_user: boolean,
    new_service_database_label: string,
    new_service_image: string,
    props: {
        session: string,
        default_db_name: string,
        default_user: string,
    },
    reset: (self: NewServiceDatabaseFormVm, ...string) -> (),
    valid: (self: NewServiceDatabaseFormVm, ...string) -> boolean,
}

-- new_service/import_form/import_form.vm.luau
export type NewServiceImportFormVm = {
    deploy_after: boolean,
    drop_domains: boolean,
    import_busy: boolean,
    import_conflict: boolean,
    import_error: string,
    import_file: string,
    import_has_missing: boolean,
    import_has_project_env: boolean,
    import_has_project_missing: boolean,
    import_has_secret_missing: boolean,
    import_has_service_missing: boolean,
    import_has_warnings: boolean,
    import_message: string,
    import_missing_provider: string,
    import_project_env: { [any]: any },
    import_provider_id: string,
    import_providers: { [any]: any },
    import_report: boolean,
    import_warnings: { [any]: any },
    project_values_text: string,
    secret_values_text: string,
    service_title: string,
    service_values_text: string,
    yaml_text: string,
    import_preset_file: string,
    import_preset_yaml: string,
    infra_category: string,
    infra_mode: boolean,
    new_service_brokers: string,
    new_service_databases: string,
    new_service_project_name: string,
    new_service_storages: string,
    new_service_templates: string,
    props: {},
    reset: (self: NewServiceImportFormVm, ...string) -> (),
    valid: (self: NewServiceImportFormVm, ...string) -> boolean,
}

-- new_service/template_form/template_form.vm.luau
export type NewServiceTemplateFormVm = {
    template_title: string,
    new_service_template_name: string,
    new_service_template_values: string,
    new_service_template_vars: string,
    props: {
        session: string,
    },
    reset: (self: NewServiceTemplateFormVm, ...string) -> (),
    valid: (self: NewServiceTemplateFormVm, ...string) -> boolean,
}

-- new_service/template_var/template_var.vm.luau
export type NewServiceTemplateVarVm = {
    typed: string,
    var_key: string,
    props: {
        var_number: string,
        var_label: string,
        var_hint: string,
        stamp: string,
    },
    reset: (self: NewServiceTemplateVarVm, ...string) -> (),
    valid: (self: NewServiceTemplateVarVm, ...string) -> boolean,
}

-- new_service/new_service.vm.luau
export type NewServiceVm = {
    import_preset_file: string,
    import_preset_yaml: string,
    infra_category: string,
    infra_mode: boolean,
    new_service_brokers: string,
    new_service_busy: boolean,
    new_service_database_name: string,
    new_service_database_user: string,
    new_service_databases: string,
    new_service_form_session: string,
    new_service_message: string,
    new_service_project_name: string,
    new_service_step: string,
    new_service_storages: string,
    new_service_template_session: string,
    new_service_templates: string,
    props: {},
    reset: (self: NewServiceVm, ...string) -> (),
    valid: (self: NewServiceVm, ...string) -> boolean,
}

-- service/access/access.vm.luau
export type ServiceAccessVm = {
    infra_access_is_bucket: string,
    infra_access_rows: string,
    selected_service: string,
    props: {},
    reset: (self: ServiceAccessVm, ...string) -> (),
    valid: (self: ServiceAccessVm, ...string) -> boolean,
}

-- service/advanced/advanced.vm.luau
export type ServiceAdvancedVm = {
    selected_service: string,
    service_action_message: string,
    service_source_kind: string,
    service_warm_after_cleanup: boolean,
    service_warm_choice_locked: boolean,
    service_warm_choice_locked_reason: string,
    service_warm_choice_present: boolean,
    accept_links: unknown,
    consumer_options: unknown,
    consumers: unknown,
    consumers_count: unknown,
    dependencies: unknown,
    dependencies_count: unknown,
    dependency_options: unknown,
    is_shared_server: unknown,
    run_args: unknown,
    runtime_form: unknown,
    props: {
        spec: { [string]: any },
        service_id: string,
    },
    reset: (self: ServiceAdvancedVm, ...string) -> (),
    valid: (self: ServiceAdvancedVm, ...string) -> boolean,
}

-- service/backup_policy/backup_policy.vm.luau
export type ServiceBackupPolicyVm = {
    enabled: boolean,
    hours: string,
    keep: string,
    kind: string,
    kinds: { [any]: any },
    stop: boolean,
    time: string,
    weekday: string,
    data_backup_next: string,
    weekdays: string,
    props: {
        session: string,
        saved_enabled: boolean,
        saved_kind: string,
        saved_hours: string,
        saved_time: string,
        saved_weekday: string,
        saved_keep: string,
        saved_stop: boolean,
    },
    reset: (self: ServiceBackupPolicyVm, ...string) -> (),
    valid: (self: ServiceBackupPolicyVm, ...string) -> boolean,
}

-- service/connection/connection.vm.luau
export type ServiceConnectionVm = {
    internal_url: string,
    service_can_share: boolean,
    service_shared: boolean,
    container_port: unknown,
    containers: unknown,
    containers_count: unknown,
    database_kind: unknown,
    domain: unknown,
    external_url: unknown,
    external_url_short: unknown,
    host_port: unknown,
    internal_url_short: unknown,
    tls: unknown,
    props: {
        spec: { [string]: any },
        service_id: string,
        api_url: string,
    },
    reset: (self: ServiceConnectionVm, ...string) -> (),
    valid: (self: ServiceConnectionVm, ...string) -> boolean,
}

-- service/dados/dados.vm.luau
export type ServiceDadosVm = {
    data_backup_blocked: string,
    data_backup_checks: string,
    data_backup_enabled: boolean,
    data_backup_hours: string,
    data_backup_keep: string,
    data_backup_kind: string,
    data_backup_list_error: string,
    data_backup_ready: boolean,
    data_backup_run_label: string,
    data_backup_running: boolean,
    data_backup_session: string,
    data_backup_stop: boolean,
    data_backup_time: string,
    data_backup_weekday: string,
    data_backups: string,
    data_backups_count: number,
    data_blocked: string,
    data_can_export: boolean,
    data_encrypt: boolean,
    data_export_session: string,
    data_file_name: string,
    data_message: string,
    data_notes_text: string,
    data_parts_text: string,
    data_preview_text: string,
    data_result_text: string,
    selected_service: string,
    service_volume_count: string,
    service_volume_rows: string,
    service_volumes_supported: string,
    props: {},
    reset: (self: ServiceDadosVm, ...string) -> (),
    valid: (self: ServiceDadosVm, ...string) -> boolean,
}

-- service/databases/databases.vm.luau
export type ServiceDatabasesVm = {
    edit_session: number,
    selected_service: string,
    service_shared: boolean,
    service_shared_databases: string,
    service_shared_databases_count: string,
    shared_database_edit_env: string,
    shared_database_edit_id: string,
    shared_database_edit_limit: string,
    shared_database_edit_timeout: string,
    shared_database_url: string,
    shared_database_url_short: string,
    props: {},
    reset: (self: ServiceDatabasesVm, ...string) -> (),
    valid: (self: ServiceDatabasesVm, ...string) -> boolean,
}

-- service/deployments/deployments.vm.luau
export type ServiceDeploymentsVm = {
    release_diff_can_rollback: string,
    release_diff_groups: string,
    release_diff_is_empty: string,
    release_diff_open: boolean,
    release_diff_release_id: string,
    release_diff_title: string,
    service_deployments: string,
    service_deployments_count: string,
    service_webhook_supported: string,
    service_webhook_url: string,
    props: {},
    reset: (self: ServiceDeploymentsVm, ...string) -> (),
    valid: (self: ServiceDeploymentsVm, ...string) -> boolean,
}

-- service/domains/domains.vm.luau
export type ServiceDomainsVm = {
    domain: string,
    port: string,
    tcp_container_port: string,
    tcp_host_port: string,
    tcp_label: string,
    tcp_tls: boolean,
    tls: boolean,
    props: {
        service_id: string,
        domains: { any },
        domains_count: number,
        tcp_ports: { any },
        tcp_ports_count: number,
        suggestions: { any },
        suggestions_count: number,
        action_message: string,
    },
    reset: (self: ServiceDomainsVm, ...string) -> (),
    valid: (self: ServiceDomainsVm, ...string) -> boolean,
}

-- service/edit_shared_database/edit_shared_database.vm.luau
export type ServiceEditSharedDatabaseVm = {
    env_var: string,
    limit: string,
    overwrite: boolean,
    skip_env: boolean,
    timeout: string,
    shared_database_edit_name: string,
    props: {
        session: number,
        saved_env: string,
        saved_limit: string,
        saved_timeout: string,
    },
    reset: (self: ServiceEditSharedDatabaseVm, ...string) -> (),
    valid: (self: ServiceEditSharedDatabaseVm, ...string) -> boolean,
}

-- service/environment/environment.vm.luau
export type ServiceEnvironmentVm = {
    env_text_open: boolean,
    header_revision: string,
    selected_service: string,
    service_env: string,
    service_secrets: string,
    service_secrets_count: string,
    env_count: unknown,
    env_text: unknown,
    props: {
        spec: { [string]: any },
    },
    reset: (self: ServiceEnvironmentVm, ...string) -> (),
    valid: (self: ServiceEnvironmentVm, ...string) -> boolean,
}

-- service/export_data/export_data.vm.luau
export type ServiceExportDataVm = {
    encrypt: boolean,
    props: {
        session: string,
        encrypt_default: boolean,
    },
    reset: (self: ServiceExportDataVm, ...string) -> (),
    valid: (self: ServiceExportDataVm, ...string) -> boolean,
}

-- service_export_window/export_body/export_body.vm.luau
export type ServiceExportWindowExportBodyVm = {
    picked: { [any]: any },
    export_plan: string,
    export_service_id: string,
    export_blocked: unknown,
    export_has_vars: unknown,
    export_picked_count: unknown,
    export_project: unknown,
    export_service: unknown,
    export_service_count: unknown,
    export_service_vars: unknown,
    export_vars: unknown,
    props: {},
    reset: (self: ServiceExportWindowExportBodyVm, ...string) -> (),
    valid: (self: ServiceExportWindowExportBodyVm, ...string) -> boolean,
}

-- service/general/general.vm.luau
export type ServiceGeneralVm = {
    account_repo: string,
    archive_path: string,
    archive_upload_active: boolean,
    archive_upload_percent: number,
    build_path: string,
    build_stage: string,
    compose_text: string,
    context_path: string,
    dockerfile: string,
    git_account: string,
    git_branch: string,
    git_secret: string,
    git_user: string,
    gitea_branches: { [any]: any },
    gitea_busy: boolean,
    gitea_message: string,
    gitea_repos: { [any]: any },
    image_repo: string,
    image_tag: string,
    loaded_id: string,
    repo_url: string,
    service_port: string,
    submodules: boolean,
    volume_choice: string,
    watch_paths: string,
    compose_volume_open: boolean,
    compose_volume_options: string,
    gitea_providers: string,
    provider_tab: string,
    registry_picker_busy: boolean,
    registry_picker_image: string,
    registry_picker_message: string,
    registry_picker_repos: string,
    registry_picker_tags: string,
    service_action_message: string,
    service_loading: boolean,
    service_source_kind: string,
    props: {
        session: string,
    },
    reset: (self: ServiceGeneralVm, ...string) -> (),
    valid: (self: ServiceGeneralVm, ...string) -> boolean,
}

-- service/healthcheck/healthcheck.vm.luau
export type ServiceHealthcheckVm = {
    interval: string,
    kind: string,
    kinds: { [any]: any },
    path: string,
    retries: string,
    start: string,
    status: string,
    timeout: string,
    service_action_message: string,
    props: {
        service_id: string,
        saved: { [string]: any },
    },
    reset: (self: ServiceHealthcheckVm, ...string) -> (),
    valid: (self: ServiceHealthcheckVm, ...string) -> boolean,
}

-- service/infra_grant/infra_grant.vm.luau
export type ServiceInfraGrantVm = {
    name: string,
    project: string,
    infra_access_needs_name: string,
    infra_project_options: string,
    props: {
        service_id: string,
    },
    reset: (self: ServiceInfraGrantVm, ...string) -> (),
    valid: (self: ServiceInfraGrantVm, ...string) -> boolean,
}

-- service/jobs/jobs.vm.luau
export type ServiceJobsVm = {
    pre_deploy_available_jobs: string,
    pre_deploy_checks: string,
    pre_deploy_checks_count: string,
    selected_service: string,
    service_jobs_grid: string,
    service_jobs_linked_count: number,
    props: {},
    reset: (self: ServiceJobsVm, ...string) -> (),
    valid: (self: ServiceJobsVm, ...string) -> boolean,
}

-- service/links/links.vm.luau
export type ServiceLinksVm = {
    deliver_bucket: boolean,
    deliver_database: boolean,
    deliver_host: boolean,
    deliver_port: boolean,
    deliver_url: boolean,
    editing: string,
    editing_title: string,
    env_prefix: string,
    link_options: string,
    name_bucket: string,
    name_database: string,
    name_host: string,
    name_port: string,
    name_url: string,
    public_read: boolean,
    resource_name: string,
    target_id: string,
    target_kind: string,
    hint_bucket: unknown,
    hint_database: unknown,
    hint_host: unknown,
    hint_port: unknown,
    hint_url: unknown,
    links: unknown,
    links_count: unknown,
    warn_bucket: unknown,
    warn_database: unknown,
    warn_host: unknown,
    warn_port: unknown,
    warn_url: unknown,
    props: {
        session: { [string]: any },
        spec: { [string]: any },
        service_id: string,
    },
    reset: (self: ServiceLinksVm, ...string) -> (),
    valid: (self: ServiceLinksVm, ...string) -> boolean,
}

-- service/logs/logs.vm.luau
export type ServiceLogsVm = {
    executions: { [any]: any },
    executions_visible: boolean,
    selected_label: string,
    selected_none: boolean,
    props: {
        service_id: string,
        service_name: string,
        api_url: string,
        api_token: string,
    },
    reset: (self: ServiceLogsVm, ...string) -> (),
    valid: (self: ServiceLogsVm, ...string) -> boolean,
}

-- service/migrar/migrar.vm.luau
export type ServiceMigrarVm = {
    database: string,
    destination: string,
    env_var: string,
    migration_can_finish: boolean,
    migration_destinations: string,
    migration_has: boolean,
    migration_status: string,
    migration_steps: string,
    props: {
        service_id: string,
        default_database: string,
    },
    reset: (self: ServiceMigrarVm, ...string) -> (),
    valid: (self: ServiceMigrarVm, ...string) -> boolean,
}

-- service/new_shared_database/new_shared_database.vm.luau
export type ServiceNewSharedDatabaseVm = {
    env_var: string,
    limit: string,
    name: string,
    overwrite: boolean,
    project: string,
    skip_env: boolean,
    timeout: string,
    service_action_message: string,
    service_shared_database_projects: string,
    props: {
        service_id: string,
    },
    reset: (self: ServiceNewSharedDatabaseVm, ...string) -> (),
    valid: (self: ServiceNewSharedDatabaseVm, ...string) -> boolean,
}

-- service/pick_and_add/pick_and_add.vm.luau
export type ServicePickAndAddVm = {
    options: { [any]: any },
    picked: string,
    props: {
        kind: string,
        service_id: string,
        count: number,
        choices: { any },
        label: string,
    },
    reset: (self: ServicePickAndAddVm, ...string) -> (),
    valid: (self: ServicePickAndAddVm, ...string) -> boolean,
}

-- service/remote_links/remote_links.vm.luau
export type ServiceRemoteLinksVm = {
    allow_plain: boolean,
    endpoint_id: string,
    endpoint_options: string,
    env_prefix: string,
    generate: boolean,
    local_secret_exists: boolean,
    plan_ready: boolean,
    preview_rows: string,
    project_id: string,
    project_options: string,
    remote_service_id: string,
    replace: boolean,
    secret_name: string,
    server_id: string,
    server_options: string,
    service_options: string,
    steps: string,
    warnings: string,
    links: unknown,
    links_count: unknown,
    props: {
        session: { [string]: any },
        spec: { [string]: any },
    },
    reset: (self: ServiceRemoteLinksVm, ...string) -> (),
    valid: (self: ServiceRemoteLinksVm, ...string) -> boolean,
}

-- service/runtime/runtime.vm.luau
export type ServiceRuntimeVm = {
    autostart: boolean,
    registry_auto_deploy: boolean,
    replicas: string,
    run_command: string,
    selected_service: string,
    props: {
        service_id: string,
        saved: { [string]: any },
        source_kind: string,
        run_args: string,
        warm_present: boolean,
        warm_checked: boolean,
        warm_locked: boolean,
        warm_locked_reason: string,
        action_message: string,
    },
    reset: (self: ServiceRuntimeVm, ...string) -> (),
    valid: (self: ServiceRuntimeVm, ...string) -> boolean,
}

-- service/service.vm.luau
export type ServiceVm = {
    api_token: string,
    daemon_uptime: string,
    header_revision: string,
    migration_default_database: string,
    overview_containers: string,
    overview_cpu: string,
    overview_cpu_percent: number,
    overview_environment_count: number,
    overview_icon: string,
    overview_memory: string,
    overview_memory_limit: string,
    overview_memory_percent: number,
    overview_name: string,
    overview_notice: string,
    overview_notice_detail: string,
    overview_provider: string,
    overview_replicas: string,
    overview_replicas_note: string,
    overview_runtime: string,
    overview_status: string,
    overview_subtitle: string,
    overview_tone: string,
    screen: string,
    selected_service: string,
    service_action_message: string,
    service_can_migrate: boolean,
    service_databases_tab: boolean,
    service_deploy_elapsed: string,
    service_deploy_running: boolean,
    service_description: string,
    service_description_message: string,
    service_error: string,
    service_general_session: string,
    service_is_infra: boolean,
    service_jobs_count: number,
    service_name: string,
    service_pending_deploy_visible: boolean,
    service_port_suggestions: string,
    service_port_suggestions_count: string,
    service_project: string,
    service_project_id: string,
    service_warm_color: string,
    service_warm_label: string,
    service_warm_reason: string,
    service_warm_visible: boolean,
    services_label: string,
    tab: string,
    view: string,
    domains: unknown,
    domains_count: unknown,
    healthcheck_form: unknown,
    tcp_ports: unknown,
    tcp_ports_count: unknown,
    props: {
        spec: { [string]: any },
        api_url: string,
    },
    reset: (self: ServiceVm, ...string) -> (),
    valid: (self: ServiceVm, ...string) -> boolean,
}

-- service/volume_attach/volume_attach.vm.luau
export type ServiceVolumeAttachVm = {
    existing: string,
    name: string,
    read_only: boolean,
    target: string,
    service_volume_options: string,
    props: {
        service_id: string,
    },
    reset: (self: ServiceVolumeAttachVm, ...string) -> (),
    valid: (self: ServiceVolumeAttachVm, ...string) -> boolean,
}

-- shell/deployments/deployments.vm.luau
export type ShellDeploymentsVm = {
    daemon_uptime: string,
    data_loading: boolean,
    deploy_engine_recent_sort: string,
    deployments: string,
    deployments_message: string,
    deployments_sort: string,
    host_ports_sort: string,
    ingress_sort: string,
    monitoring_sort: string,
    registry_repos_sort: string,
    registry_tags_sort: string,
    runtime_containers_sort: string,
    runtime_images_sort: string,
    runtime_networks_sort: string,
    runtime_volumes_sort: string,
    services_label: string,
    props: {},
    reset: (self: ShellDeploymentsVm, ...string) -> (),
    valid: (self: ShellDeploymentsVm, ...string) -> boolean,
}

-- shell/destroy_environment/destroy_environment.vm.luau
export type ShellDestroyEnvironmentVm = {
    delete_volumes: boolean,
    typed: string,
    environment_destroy_hint: string,
    environment_destroy_title: string,
    explorer_address: string,
    explorer_address_editing: boolean,
    explorer_can_back: boolean,
    explorer_can_compare: boolean,
    explorer_can_copy: boolean,
    explorer_can_forward: boolean,
    explorer_can_logs: boolean,
    explorer_can_new_environment: boolean,
    explorer_can_paste: boolean,
    explorer_can_properties: boolean,
    explorer_can_redo: boolean,
    explorer_can_rename: boolean,
    explorer_can_undo: boolean,
    explorer_can_up: boolean,
    explorer_cell_height: number,
    explorer_cell_width: number,
    explorer_content: string,
    explorer_crumb: string,
    explorer_deploy_action: string,
    explorer_deploy_label: string,
    explorer_dialog_is_busy: boolean,
    explorer_drop_accepts: string,
    explorer_drop_target: string,
    explorer_filter: string,
    explorer_filtering: boolean,
    explorer_group_actions: string,
    explorer_group_is_mixed: boolean,
    explorer_hint: string,
    explorer_location_icon: string,
    explorer_mode: string,
    explorer_new_action: string,
    explorer_new_environment_of: string,
    explorer_new_label: string,
    explorer_new_project: boolean,
    explorer_new_project_name: string,
    explorer_new_project_problem: string,
    explorer_nodes: string,
    explorer_open: string,
    explorer_properties: string,
    explorer_properties_kind: string,
    explorer_properties_name: string,
    explorer_properties_summary: string,
    explorer_properties_tab: string,
    explorer_remote_project: string,
    explorer_remote_server: string,
    explorer_rename_text: string,
    explorer_renaming: string,
    explorer_row: string,
    explorer_rows: string,
    explorer_selected: string,
    explorer_selection: string,
    explorer_show_status: boolean,
    explorer_show_toolbar: boolean,
    explorer_sizes: string,
    explorer_sort_mode: string,
    explorer_status: string,
    explorer_status_tone: string,
    explorer_summary: string,
    explorer_tabs: string,
    explorer_target: string,
    explorer_title: string,
    props: {
        session: string,
        name_hint: string,
    },
    reset: (self: ShellDestroyEnvironmentVm, ...string) -> (),
    valid: (self: ShellDestroyEnvironmentVm, ...string) -> boolean,
}

-- shell/environment_compare/environment_compare.vm.luau
export type ShellEnvironmentCompareVm = {
    environment_compare_title: string,
    environment_destroy_hint: string,
    environment_destroy_name: string,
    environment_destroy_open: boolean,
    environment_destroy_session: string,
    environment_destroy_title: string,
    environment_only_label: string,
    environment_pairs: string,
    environment_project_env_count: string,
    environment_project_env_rows: string,
    props: {},
    reset: (self: ShellEnvironmentCompareVm, ...string) -> (),
    valid: (self: ShellEnvironmentCompareVm, ...string) -> boolean,
}

-- shell/explorer/explorer_grant/explorer_grant.vm.luau
export type ShellExplorerExplorerGrantVm = {
    env: string,
    limit: string,
    name: string,
    overwrite: boolean,
    skip_env: boolean,
    timeout: string,
    grant_can_create: boolean,
    grant_existing: string,
    grant_is_busy: boolean,
    grant_is_open: boolean,
    grant_item_id: string,
    grant_item_name: string,
    grant_problem: string,
    grant_project_id: string,
    grant_project_name: string,
    grant_project_path: string,
    grant_resource_kind: string,
    grant_session: number,
    grant_suggested_name: string,
    props: {
        session: number,
    },
    reset: (self: ShellExplorerExplorerGrantVm, ...string) -> (),
    valid: (self: ShellExplorerExplorerGrantVm, ...string) -> boolean,
}

-- shell/explorer/explorer_job/explorer_job.vm.luau
export type ShellExplorerExplorerJobVm = {
    header_revision: string,
    job_description: string,
    job_detail: string,
    job_form_session: string,
    job_name: string,
    job_runs: string,
    job_tab: string,
    selected_job: string,
    props: {},
    reset: (self: ShellExplorerExplorerJobVm, ...string) -> (),
    valid: (self: ShellExplorerExplorerJobVm, ...string) -> boolean,
}

-- shell/explorer/explorer_properties/explorer_properties.vm.luau
export type ShellExplorerExplorerPropertiesVm = {
    edit_project_description: string,
    explorer_address: string,
    explorer_address_editing: boolean,
    explorer_can_back: boolean,
    explorer_can_compare: boolean,
    explorer_can_copy: boolean,
    explorer_can_forward: boolean,
    explorer_can_logs: boolean,
    explorer_can_new_environment: boolean,
    explorer_can_paste: boolean,
    explorer_can_properties: boolean,
    explorer_can_redo: boolean,
    explorer_can_rename: boolean,
    explorer_can_undo: boolean,
    explorer_can_up: boolean,
    explorer_cell_height: number,
    explorer_cell_width: number,
    explorer_content: string,
    explorer_crumb: string,
    explorer_deploy_action: string,
    explorer_deploy_label: string,
    explorer_dialog_is_busy: boolean,
    explorer_drop_accepts: string,
    explorer_drop_target: string,
    explorer_filter: string,
    explorer_filtering: boolean,
    explorer_group_actions: string,
    explorer_group_is_mixed: boolean,
    explorer_hint: string,
    explorer_location_icon: string,
    explorer_mode: string,
    explorer_new_action: string,
    explorer_new_environment_of: string,
    explorer_new_label: string,
    explorer_new_project: boolean,
    explorer_new_project_name: string,
    explorer_new_project_problem: string,
    explorer_nodes: string,
    explorer_open: string,
    explorer_properties: string,
    explorer_properties_kind: string,
    explorer_properties_name: string,
    explorer_properties_summary: string,
    explorer_properties_tab: string,
    explorer_remote_project: string,
    explorer_remote_server: string,
    explorer_rename_text: string,
    explorer_renaming: string,
    explorer_row: string,
    explorer_rows: string,
    explorer_selected: string,
    explorer_selection: string,
    explorer_show_status: boolean,
    explorer_show_toolbar: boolean,
    explorer_sizes: string,
    explorer_sort_mode: string,
    explorer_status: string,
    explorer_status_tone: string,
    explorer_summary: string,
    explorer_tabs: string,
    explorer_target: string,
    explorer_title: string,
    header_revision: string,
    project_databases: string,
    project_databases_count: string,
    project_shared_servers_count: string,
    selected_project_id: string,
    props: {},
    reset: (self: ShellExplorerExplorerPropertiesVm, ...string) -> (),
    valid: (self: ShellExplorerExplorerPropertiesVm, ...string) -> boolean,
}

-- shell/explorer/explorer_remote_service/explorer_remote_service.vm.luau
export type ShellExplorerExplorerRemoteServiceVm = {
    network_has_addresses: boolean,
    network_local_project_id: string,
    network_local_projects: string,
    network_local_service_id: string,
    network_local_services: string,
    network_message: string,
    network_project_id: string,
    network_project_name: string,
    network_server_id: string,
    network_server_name: string,
    network_server_warning: string,
    network_service_id: string,
    network_service_name: string,
    network_service_pairs: string,
    network_service_status: string,
    network_service_tone: string,
    network_service_type: string,
    props: {},
    reset: (self: ShellExplorerExplorerRemoteServiceVm, ...string) -> (),
    valid: (self: ShellExplorerExplorerRemoteServiceVm, ...string) -> boolean,
}

-- shell/explorer/explorer.vm.luau
export type ShellExplorerVm = {
    environment_compare_title: string,
    environment_destroy_hint: string,
    environment_destroy_name: string,
    environment_destroy_open: boolean,
    environment_destroy_session: string,
    environment_destroy_title: string,
    environment_only_label: string,
    environment_pairs: string,
    environment_project_env_count: string,
    environment_project_env_rows: string,
    explorer_address: string,
    explorer_address_editing: boolean,
    explorer_can_back: boolean,
    explorer_can_compare: boolean,
    explorer_can_copy: boolean,
    explorer_can_forward: boolean,
    explorer_can_logs: boolean,
    explorer_can_new_environment: boolean,
    explorer_can_paste: boolean,
    explorer_can_properties: boolean,
    explorer_can_redo: boolean,
    explorer_can_rename: boolean,
    explorer_can_undo: boolean,
    explorer_can_up: boolean,
    explorer_cell_height: number,
    explorer_cell_width: number,
    explorer_content: string,
    explorer_crumb: string,
    explorer_deploy_action: string,
    explorer_deploy_label: string,
    explorer_dialog_is_busy: boolean,
    explorer_drop_accepts: string,
    explorer_drop_target: string,
    explorer_filter: string,
    explorer_filtering: boolean,
    explorer_group_actions: string,
    explorer_group_is_mixed: boolean,
    explorer_hint: string,
    explorer_location_icon: string,
    explorer_mode: string,
    explorer_new_action: string,
    explorer_new_environment_of: string,
    explorer_new_label: string,
    explorer_new_project: boolean,
    explorer_new_project_name: string,
    explorer_new_project_problem: string,
    explorer_nodes: string,
    explorer_open: string,
    explorer_properties: string,
    explorer_properties_kind: string,
    explorer_properties_name: string,
    explorer_properties_summary: string,
    explorer_properties_tab: string,
    explorer_remote_project: string,
    explorer_remote_server: string,
    explorer_rename_text: string,
    explorer_renaming: string,
    explorer_row: string,
    explorer_rows: string,
    explorer_selected: string,
    explorer_selection: string,
    explorer_show_status: boolean,
    explorer_show_toolbar: boolean,
    explorer_sizes: string,
    explorer_sort_mode: string,
    explorer_status: string,
    explorer_status_tone: string,
    explorer_summary: string,
    explorer_tabs: string,
    explorer_target: string,
    explorer_title: string,
    grant_can_create: boolean,
    grant_existing: string,
    grant_is_busy: boolean,
    grant_is_open: boolean,
    grant_item_id: string,
    grant_item_name: string,
    grant_problem: string,
    grant_project_id: string,
    grant_project_name: string,
    grant_project_path: string,
    grant_resource_kind: string,
    grant_session: number,
    grant_suggested_name: string,
    props: {
        service_spec: { [string]: any },
        api_url: string,
    },
    reset: (self: ShellExplorerVm, ...string) -> (),
    valid: (self: ShellExplorerVm, ...string) -> boolean,
}

-- shell/project_databases/project_databases.vm.luau
export type ShellProjectDatabasesVm = {
    edit_env: string,
    edit_id: string,
    edit_limit: string,
    edit_name: string,
    edit_overwrite: boolean,
    edit_skip_env: boolean,
    edit_timeout: string,
    env: string,
    limit: string,
    name: string,
    overwrite: boolean,
    server: string,
    skip_env: boolean,
    timeout: string,
    url: string,
    url_short: string,
    project_shared_servers: string,
    props: {
        project_id: string,
        databases: { any },
        databases_count: number,
        servers_count: number,
    },
    reset: (self: ShellProjectDatabasesVm, ...string) -> (),
    valid: (self: ShellProjectDatabasesVm, ...string) -> boolean,
}

-- shell/project_env/project_env.vm.luau
export type ShellProjectEnvVm = {
    has_move_target: boolean,
    header_revision: string,
    project_env: string,
    project_env_text: string,
    project_env_text_open: boolean,
    selected_project_id: string,
    props: {},
    reset: (self: ShellProjectEnvVm, ...string) -> (),
    valid: (self: ShellProjectEnvVm, ...string) -> boolean,
}

-- shell/project_secrets/project_secrets.vm.luau
export type ShellProjectSecretsVm = {
    has_move_target: boolean,
    header_revision: string,
    project_secrets: string,
    project_secrets_count: string,
    selected_project_id: string,
    props: {},
    reset: (self: ShellProjectSecretsVm, ...string) -> (),
    valid: (self: ShellProjectSecretsVm, ...string) -> boolean,
}
