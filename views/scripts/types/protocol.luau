--!strict
-- GERADO pelo daemon (src/protocol/luau_types.rs) a partir do esquema de
-- `Command`, `Response` e `Event`. Não edite à mão: regrave com
-- `make luau-types` no agregador. O teste do daemon falha se este arquivo
-- ficar atrás dos tipos do Rust.

export type ActiveDeployInfo = {
    current_state_secs: number,
    deployment_id: string,
    elapsed_secs: number,
    kind: QueueItemKind?,
    project_name: string,
    service_id: string,
    service_name: string,
    started_at: string,
    state: DeployState,
    states: { StateTransition }?,
}

export type AdvanceUnit = "hours" | "days" | "weeks" | "months"

export type ArchiveSource = {
    archive_id: string,
    build_context: string,
    dockerfile_path: string,
    original_filename: string?,
}

export type BackupDestination = {
    access_key: string,
    bucket: string,
    endpoint: string,
    path_style: boolean?,
    prefix: string?,
    region: string,
    secret_key: string?,
}

export type BackupDestinationView = {
    access_key: string?,
    bucket: string?,
    configured: boolean,
    endpoint: string?,
    path_style: boolean?,
    prefix: string?,
    recovery_configured: boolean?,
    region: string?,
    secret_set: boolean?,
}

export type BackupEntry = {
    key: string,
    last_modified: string,
    size_bytes: number,
}

export type BackupPolicy = {
    enabled: boolean,
    keep: number?,
    recurrence: Recurrence,
    stop: boolean?,
}

export type BackupRun = {
    checks: { string }?,
    error: string?,
    finished_at: string?,
    key: string?,
    op: string,
    size_bytes: number?,
    started_at: string,
    state: string,
}

export type BuildLogLine = {
    line: string,
    stream: LogStream,
    timestamp: string,
}

export type Command = "ProjectList" | "GetDaemonSettings" | "PruneContainers" | "PruneBuildCache" | "PruneNetworks" | "RuntimeCleanupConfigGet" | "RuntimeCleanupRunNow" | "RuntimeImages" | "RuntimeVolumes" | "RuntimeNetworks" | "Ping" | "DaemonStatus" | "DeployEngineStatus" | "GitProviderList" | "RegistryStatus" | "RegistryRepoList" | "RegistryTokenList" | {
    ProjectCreate: {
        description: string?,
        name: string,
    },
} | {
    ProjectDelete: {
        id: string,
    },
} | {
    ProjectUpdate: {
        description: string?,
        id: string,
        name: string,
    },
} | {
    ProjectServicesReorder: {
        project_id: string,
        service_ids: { string },
    },
} | {
    EnvironmentCreate: {
        name: string,
        project_id: string,
    },
} | {
    EnvironmentList: {
        project_id: string,
    },
} | {
    EnvironmentCompare: {
        project_id: string,
    },
} | {
    EnvironmentPromote: {
        from_service_id: string,
        to_service_id: string,
    },
} | {
    EnvironmentDestroy: {
        confirm_name: string,
        delete_volumes: boolean?,
        project_id: string,
    },
} | {
    ProjectEnvSet: {
        env_comments: { EnvComment },
        env_vars: { EnvVar },
        project_id: string,
    },
} | {
    ServiceCreate: ServiceSpec,
} | {
    ServiceUpdate: {
        id: string,
        spec: ServiceSpec,
    },
} | {
    ServiceDescriptionSet: {
        description: string,
        service_id: string,
    },
} | {
    ServiceDelete: {
        delete_external_volumes: boolean?,
        delete_volumes: boolean?,
        id: string,
    },
} | {
    ServiceVolumeAttach: {
        service_id: string,
        volume: VolumeMount,
    },
} | {
    ServiceVolumeDetach: {
        container_path: string,
        service_id: string,
    },
} | {
    ServiceList: {
        project_id: string,
    },
} | {
    ServiceGet: {
        id: string,
    },
} | {
    DeployStart: {
        service_id: string,
    },
} | {
    DeployWithDependencies: {
        service_id: string,
        skip: { string }?,
        skip_running: boolean?,
    },
} | {
    ProjectDeploy: {
        project_id: string,
        skip: { string }?,
        skip_running: boolean?,
    },
} | {
    DeployWithDependenciesPlan: {
        service_id: string,
        skip: { string }?,
        skip_running: boolean?,
    },
} | {
    ProjectDeployPlan: {
        project_id: string,
        skip: { string }?,
        skip_running: boolean?,
    },
} | {
    DeployAbort: {
        deployment_id: string,
    },
} | {
    DeployRollback: {
        service_id: string,
    },
} | {
    ReleaseList: {
        service_id: string,
    },
} | {
    ReleaseDiff: {
        against_release_id: string?,
        release_id: string,
    },
} | {
    ReleaseRollback: {
        release_id: string,
    },
} | {
    DeployHistory: {
        limit: number,
        service_id: string,
    },
} | {
    DeployDelete: {
        deployment_id: string,
    },
} | {
    ServiceStop: {
        service_id: string,
    },
} | {
    ServiceReload: {
        service_id: string,
    },
} | {
    RecentDeployments: {
        limit: number,
    },
} | {
    GetBuildLogs: {
        deployment_id: string,
    },
} | {
    LogsGet: {
        service_id: string,
        tail: number,
    },
} | {
    LogsHistory: {
        before: string?,
        container_id: string?,
        container_ids: { string }?,
        limit: number,
        service_id: string,
    },
} | {
    LogsExecutions: {
        service_id: string,
    },
} | {
    LogsExecutionDelete: {
        container_ids: { string },
        service_id: string,
    },
} | {
    LogsSubscribe: {
        service_id: string,
        tail: number,
    },
} | {
    LogsUnsubscribe: {
        service_id: string,
    },
} | {
    MetricsSubscribe: {
        service_id: string,
    },
} | {
    MetricsUnsubscribe: {
        service_id: string,
    },
} | {
    ServiceConnectionInfo: {
        service_id: string,
    },
} | {
    SharedAccessList: {
        server_service_id: string,
    },
} | {
    SharedAccessGrant: {
        project_id: string,
        server_service_id: string,
    },
} | {
    SharedAccessRevoke: {
        project_id: string,
        server_service_id: string,
    },
} | "InfraList" | "DependencyGraph" | {
    InfraCreate: WizardCreateReq,
} | {
    InfraAdoptPlan: {
        service_id: string,
    },
} | {
    InfraAdopt: {
        service_id: string,
    },
} | {
    InfraRelease: {
        service_id: string,
    },
} | {
    InfraProjectEnv: {
        project_id: string,
    },
} | {
    ManagedDatabaseList: {
        server_service_id: string,
    },
} | {
    ManagedDatabaseCreate: ManagedDatabaseCreateReq,
} | {
    ManagedDatabaseDelete: {
        id: string,
    },
} | {
    ManagedDatabaseUpdate: ManagedDatabaseUpdateReq,
} | "ManagedDatabaseListAll" | {
    MigrationStart: MigrationStartReq,
} | {
    MigrationGet: {
        id: string,
    },
} | {
    MigrationList: {
        project_id: string,
    },
} | {
    MigrationRollback: {
        id: string,
    },
} | {
    MigrationDiscard: {
        id: string,
    },
} | {
    GetWebhookUrl: {
        service_id: string,
    },
} | {
    RegenerateWebhookToken: {
        service_id: string,
    },
} | {
    SetDaemonSettings: {
        acme_email: string?,
        registry_domain: string?,
    },
} | {
    SecretSet: {
        job_id: string?,
        name: string,
        project_id: string,
        service_id: string?,
        value: string,
    },
} | {
    SecretGenerate: {
        job_id: string?,
        kind: SecretKind?,
        length: number?,
        name: string,
        on_exists: SecretOnExists?,
        project_id: string,
        service_id: string?,
    },
} | {
    SecretDelete: {
        job_id: string?,
        name: string,
        project_id: string,
        service_id: string?,
    },
} | {
    SecretList: {
        job_id: string?,
        project_id: string,
        service_id: string?,
    },
} | {
    SecretReveal: {
        job_id: string?,
        name: string,
        project_id: string,
        service_id: string?,
    },
} | "InfraAudit" | "InfraDownload" | "StateGitStatus" | {
    StateGitConfigure: {
        branch: string?,
        mode: string,
        provider_id: string?,
        remote: string?,
    },
} | "StateGitSyncNow" | "StateGitResume" | {
    StateGitResolve: {
        choice: StateGitResolveChoice,
    },
} | {
    StateGitDismissRemoval: {
        id: string,
    },
} | {
    InfraAuditAllow: {
        allowed: boolean,
        project: string,
        scope: string,
        what: string,
    },
} | {
    StopContainer: {
        id: string,
    },
} | {
    SecretMove: {
        job_id: string?,
        name: string,
        op: SecretMoveOp,
        project_id: string,
        service_id: string?,
    },
} | {
    EnvKeyRename: {
        from: string,
        job_id: string?,
        project_id: string,
        service_id: string?,
        to: string,
    },
} | {
    EnvValueSet: {
        job_id: string?,
        key: string,
        project_id: string,
        service_id: string?,
        value: EnvVarValue,
    },
} | {
    SecretRename: {
        from: string,
        job_id: string?,
        project_id: string,
        service_id: string?,
        to: string,
    },
} | {
    ServiceExportPlan: {
        service_id: string,
    },
} | {
    ServiceExport: {
        include_values: boolean,
        project_env_keys: { string }?,
        service_id: string,
    },
} | {
    ServiceDataPlan: {
        service_id: string,
    },
} | {
    ServicePortSuggestions: {
        service_id: string,
    },
} | "BackupDestinationGet" | {
    BackupDestinationSet: {
        destination: BackupDestination,
    },
} | "BackupDestinationClear" | {
    BackupDestinationTest: {
        destination: BackupDestination?,
    },
} | {
    NotificationList: {
        before: string?,
        limit: number?,
        unread_only: boolean?,
    },
} | {
    NotificationMarkRead: {
        ids: { string },
    },
} | "NotificationMarkAllRead" | {
    NotificationEmailRetry: {
        id: string,
    },
} | "ReminderList" | {
    ReminderPreview: {
        reminder: ReminderInput,
        template: NotificationTemplate?,
    },
} | {
    ReminderCalendar: {
        id: string,
    },
} | {
    ReminderCreate: {
        reminder: ReminderInput,
    },
} | {
    ReminderUpdate: {
        id: string,
        reminder: ReminderInput,
    },
} | {
    ReminderDelete: {
        id: string,
    },
} | {
    ReminderMarkHandled: {
        due_at: string,
        id: string,
    },
} | "NotificationTemplateList" | {
    NotificationTemplateSave: {
        template: NotificationTemplate,
    },
} | {
    NotificationTemplateDelete: {
        id: string,
    },
} | "EmailSettingsGet" | {
    EmailSettingsSet: {
        settings: EmailSettings,
    },
} | {
    EmailSettingsTest: {
        recipient_id: string?,
        settings: EmailSettings?,
    },
} | "EmailSettingsClear" | {
    EmailRecipientSave: {
        recipient: EmailRecipient,
    },
} | {
    EmailRecipientDelete: {
        id: string,
    },
} | {
    ServiceBackupList: {
        service_id: string,
    },
} | {
    ServiceBackupNow: {
        keep: number?,
        service_id: string,
        stop: boolean?,
    },
} | {
    ServiceBackupRestore: {
        confirm: boolean,
        key: string,
        service_id: string,
    },
} | {
    ServiceBackupDelete: {
        key: string,
        service_id: string,
    },
} | {
    ServiceBackupPolicySet: {
        policy: BackupPolicy?,
        service_id: string,
    },
} | {
    ServerRecoverStart: {
        branch: string?,
        recovery_key: string,
        remote: string,
        token: string?,
    },
} | "ServerRecoverStatus" | "ServerRecoverRun" | "ServerRecoverCancel" | "RecoveryKeyStatus" | {
    RecoveryKeyGenerate: {
        infra_branch: string?,
        infra_remote: string?,
        provider_id: string?,
        replace: boolean?,
    },
} | {
    ServiceImport: ServiceImportReq,
} | {
    JobCreate: {
        compose: string,
        description: string?,
        env_comments: { EnvComment }?,
        env_vars: { EnvVar }?,
        git_source: JobGitSource?,
        main_service: string,
        name: string,
        project_id: string,
        recurrence: Recurrence?,
        trigger_service_id: string?,
    },
} | {
    JobUpdate: {
        compose: string,
        description: string?,
        enabled: boolean,
        env_comments: { EnvComment }?,
        env_vars: { EnvVar }?,
        git_source: JobGitSource?,
        id: string,
        main_service: string,
        name: string,
        recurrence: Recurrence?,
    },
} | {
    JobDelete: {
        id: string,
    },
} | {
    JobDescriptionSet: {
        description: string,
        job_id: string,
    },
} | {
    JobRename: {
        job_id: string,
        name: string,
    },
} | {
    JobList: {
        project_id: string,
    },
} | "JobListAll" | {
    JobRunNow: {
        id: string,
    },
} | {
    JobRunCancel: {
        job_run_id: string,
    },
} | {
    JobRunHistory: {
        job_id: string,
        limit: number,
    },
} | {
    GetJobLogs: {
        job_run_id: string,
    },
} | {
    JobWarmStatus: {
        job_id: string,
    },
} | {
    JobWarm: {
        force: boolean?,
        job_id: string,
    },
} | "ServiceWarmStatusList" | {
    ServiceWarm: {
        force: boolean?,
        service_id: string,
    },
} | {
    PruneVolumes: {
        all: boolean,
    },
} | {
    PruneImages: {
        all: boolean,
    },
} | {
    RuntimeCleanupConfigSet: {
        config: RuntimeCleanupConfig,
    },
} | "WarmAfterCleanupTargets" | {
    WarmAfterCleanupChoiceSet: {
        id: string,
        warm: boolean,
    },
} | "RuntimeContainers" | {
    RemoveContainer: {
        id: string,
    },
} | {
    RemoveImage: {
        id: string,
    },
} | {
    RemoveVolume: {
        name: string,
    },
} | "VolumeList" | {
    ComposeInsertExternalVolume: {
        content: string,
        volume_name: string,
    },
} | {
    RemoveNetwork: {
        id: string,
    },
} | "StopAllManaged" | "IngressRoutes" | "RouteList" | {
    RouteSave: {
        route: Route,
    },
} | {
    RouteDelete: {
        route_id: string,
    },
} | {
    IngressReconcile: {
        service_id: string?,
    },
} | "EnvBackupList" | {
    EnvBackupRestore: {
        snapshot: string,
    },
} | {
    CheckUpdate: {
        force: boolean?,
    },
} | {
    ApplyUpdate: {
        allow_active_deploys: boolean?,
    },
} | "UpdateStatus" | "UpdateRollback" | "ApplyAppUpdate" | {
    GitProviderCreate: {
        auth_mode: GitAuthMode,
        base_url: string,
        kind: GitProviderKind,
        name: string,
        oauth_client_id: string?,
        oauth_client_secret: string?,
        pat: string?,
    },
} | {
    GitProviderDelete: {
        force: boolean?,
        id: string,
    },
} | {
    GitOAuthStart: {
        provider_id: string,
    },
} | {
    GitRepoList: {
        provider_id: string,
    },
} | {
    GitBranchList: {
        provider_id: string,
        repo_full_name: string,
    },
} | "GitRepoRefList" | {
    GitRepoRefPin: {
        pins: { GitRepoPin },
    },
} | {
    WizardCatalog: {
        search: string,
    },
} | {
    WizardCreate: WizardCreateReq,
} | "Snapshot" | {
    RegistryTagList: {
        repo: string,
    },
} | {
    RegistryTagDelete: {
        repo: string,
        tag: string,
    },
} | {
    RegistryRepoDelete: {
        repo: string,
    },
} | "RegistryGc" | {
    RegistryRetentionSet: {
        config: RegistryRetentionConfig,
    },
} | {
    RegistryTokenCreate: {
        name: string,
        scope: string,
    },
} | {
    RegistryTokenRevoke: {
        name: string,
    },
} | {
    DeployQueuePromote: {
        deployment_id: string,
    },
} | {
    DeployQueueReorder: {
        order: { string },
    },
} | {
    DeployQueuePause: {
        paused: boolean,
    },
} | "RemoteServerList" | {
    RemoteServerSave: {
        access_key: string?,
        id: string?,
        name: string?,
        scheme: RemoteServerScheme?,
    },
} | {
    RemoteServerDelete: {
        id: string,
    },
} | {
    RemoteServerTest: {
        id: string,
    },
} | {
    RemoteRpc: {
        command: Command,
        remote_server_id: string,
    },
} | "SecretsPublicKey" | {
    SecretSealedExport: {
        name: string,
        project_id: string,
        recipient_public_key: string,
        service_id: string?,
    },
} | {
    SecretSealedSet: {
        envelope: string,
        name: string,
        on_exists: SecretOnExists?,
        project_id: string,
        service_id: string?,
    },
} | {
    RemoteSecretCopy: {
        destination: RemoteSecretLocation,
        destination_name: string?,
        generate_if_missing: boolean?,
        kind: SecretKind?,
        name: string,
        on_exists: SecretOnExists?,
        source: RemoteSecretLocation,
    },
} | {
    RemoteServiceSecretsCopy: {
        on_exists: SecretOnExists?,
        project_id: string,
        remote_server_id: string,
        remote_service_id: string,
    },
} | {
    RemoteEnvImportPlan: {
        destination: RemoteSecretLocation,
        source: RemoteSecretLocation,
    },
} | {
    RemoteEnvImport: {
        destination: RemoteSecretLocation,
        on_exists: SecretOnExists?,
        secrets: { string }?,
        source: RemoteSecretLocation,
        variables: { string }?,
    },
} | {
    RemoteLinkPlan: {
        endpoint: RemoteEndpoint?,
        env_names: { [string]: string }?,
        env_prefix: string?,
        remote_project_id: string,
        remote_server_id: string,
        remote_service_id: string,
        secret_name: string?,
        service_id: string,
    },
} | {
    RemoteLinkSet: {
        allow_plain: boolean?,
        link: RemoteLink,
        service_id: string,
    },
} | {
    RemoteLinkDelete: {
        remote_server_id: string,
        remote_service_id: string,
        service_id: string,
    },
}

export type ComposeSource = {
    content: string,
    ingress_service: string?,
}

export type ContainerMetricsPoint = {
    container_id: string,
    cpu_percent: number,
    mem_limit_bytes: number,
    mem_used_bytes: number,
    net_rx_bytes: number,
    net_tx_bytes: number,
    service_id: string,
    timestamp: string,
}

export type DaemonStatus = {
    server_time: string,
    services_running: number,
    services_total: number,
    uptime_secs: number,
    version: string,
}

export type DashboardCheck = {
    job_id: string,
    name: string,
}

export type DashboardProject = {
    project_id: string,
    project_name: string,
    services: { DashboardService },
}

export type DashboardService = {
    branch: string?,
    domains: { string },
    engine: string?,
    image: string?,
    kind: string,
    kind_label: string,
    name: string,
    port: number,
    pre_deploy_checks: { DashboardCheck },
    repo_url: string?,
    service_id: string,
    status: string,
    warm: ServiceWarmStatus?,
    webhook: string?,
}

export type DataPart = {
    kind: string,
    name: string,
    size_bytes: number?,
}

export type DeliveryStatus = "pending" | "sent" | "failed" | "canceled"

export type DependencyEdge = {
    from_project: string,
    from_service: string?,
    kind: DependencyKind,
    to_project: string,
    to_service: string,
}

export type DependencyGraph = {
    edges: { DependencyEdge },
    projects: { DependencyProject },
}

export type DependencyKind = "Link" | "DependsOn" | "Uses" | "Access"

export type DependencyProject = {
    id: string,
    infra_host: boolean,
    name: string,
    services: { DependencyService },
}

export type DependencyService = {
    id: string,
    is_running: boolean,
    name: string,
}

export type DeployBatchItem = {
    deployment_id: string?,
    message: string?,
    service_id: string,
    service_name: string,
    status: DeployBatchStatus,
    wave: number,
}

export type DeployBatchStatus = "Queued" | "Skipped" | "Blocked" | "Failed"

export type DeployEngineSummary = {
    active: { ActiveDeployInfo },
    failed_24h: number,
    paused: boolean,
    queued: { ActiveDeployInfo },
    recent: { ActiveDeployInfo },
    successful_24h: number,
    total_24h: number,
    uptime_secs: number,
    version: string,
}

export type DeployState = "Pending" | "ResolvingDeps" | "PullingImage" | "CloningRepo" | "BuildingImage" | "Staging" | "HealthcheckPolling" | "SwappingIn" | "Draining" | "Promoting" | "Live" | "Stopped" | "RollingBack" | "Failed" | "Pruning" | "ComposingUp" | "PreDeployCheck"

export type Deployment = {
    finished_at: string?,
    id: string,
    image: string,
    service_id: string,
    started_at: string,
    state: DeployState,
    states_log: { StateTransition },
}

export type DeploymentSummary = {
    deployment: Deployment,
    project_name: string,
    service_name: string,
}

export type DomainRoute = {
    domain: string,
    port: number?,
    tls: boolean?,
}

export type EmailCheck = {
    at: string,
    enabled: boolean,
    every_days: number,
    recipient_id: string?,
    send_message: boolean?,
}

export type EmailCheckResult = {
    at: string,
    message: string?,
    succeeded: boolean,
}

export type EmailRecipient = {
    address: string,
    id: string,
    name: string,
}

export type EmailSecurity = "starttls" | "tls" | "none"

export type EmailSettings = {
    check: EmailCheck?,
    enabled: boolean?,
    from_address: string,
    from_name: string?,
    host: string,
    language: NotificationLanguage?,
    password: string?,
    port: number,
    security: EmailSecurity?,
    username: string?,
}

export type EmailSettingsView = {
    last_check: EmailCheckResult?,
    next_check_at: string?,
    password_set: boolean,
    recipients: { EmailRecipient },
    settings: EmailSettings?,
}

export type EnvComment = {
    before_key: string?,
    text: string,
}

export type EnvVar = {
    key: string,
    value: EnvVarValue,
}

export type EnvVarValue = {
    Plain: string?,
    Secret: string?,
}

export type EnvironmentComparison = {
    environment_name: string,
    environment_project_id: string,
    only_in_environment: { string }?,
    only_in_origin: { string }?,
    origin_project_id: string,
    origin_project_name: string,
    project_env_changes: { ReleaseChange },
    services: { EnvironmentServicePair },
}

export type EnvironmentOf = {
    name: string,
    origin_project_id: string,
    service_origins: { [string]: string }?,
}

export type EnvironmentServicePair = {
    can_bring_from_origin: boolean,
    can_promote_to_origin: boolean,
    changes: { ReleaseChange },
    environment_release_id: string?,
    environment_release_number: number?,
    environment_service_id: string,
    note: string?,
    origin_release_id: string?,
    origin_release_number: number?,
    origin_service_id: string,
    same_image: boolean,
    service_name: string,
}

export type EnvironmentSummary = {
    name: string,
    project_id: string,
    project_name: string,
}

export type Event = "DeployQueueChanged" | {
    BuildLog: ({
        deployment_id: string,
        line: string,
        service_id: string,
        timestamp: string,
    })?,
    ContainerMetrics: ContainerMetricsPoint?,
    DaemonReady: ({
        version: string,
    })?,
    DeployProgress: ({
        deployment_id: string,
        description: string,
        percent: number,
        phase: string,
        service_id: string,
    })?,
    DeployStateChanged: ({
        deployment_id: string,
        message: string?,
        service_id: string,
        state: DeployState,
        timestamp: string,
    })?,
    Error: ({
        code: string,
        message: string,
    })?,
    JobLogLine: ({
        job_id: string,
        job_run_id: string,
        line: string,
        stream: LogStream,
        timestamp: string,
    })?,
    JobRunStateChanged: ({
        job_id: string,
        job_run_id: string,
        running: boolean,
        success: boolean?,
    })?,
    JobWarmChanged: ({
        error: string?,
        job_id: string,
        success: boolean?,
        warming: boolean,
    })?,
    LogLine: ({
        container_id: string,
        line: string,
        service_id: string,
        stream: LogStream,
        timestamp: string,
    })?,
    RegistryPush: ({
        digest: string,
        repo: string,
        tag: string,
    })?,
    RuntimeCleanupCompleted: ({
        at: string,
        results: { RuntimeCleanupResourceResult },
    })?,
    ServiceStatusChanged: ({
        service_id: string,
        status: ServiceStatus,
    })?,
    ServiceWarmChanged: ({
        error: string?,
        service_id: string,
        success: boolean?,
        warming: boolean,
    })?,
    SystemMetrics: SystemMetricsPoint?,
}

export type GitAccount = {
    avatar_url: string?,
    login: string,
}

export type GitAuthMode = "OAuth" | "Pat"

export type GitBranch = {
    name: string,
}

export type GitProvider = {
    account: GitAccount?,
    auth_mode: GitAuthMode,
    base_url: string,
    created_at: string,
    id: string,
    kind: GitProviderKind,
    name: string,
    oauth_client_id: string?,
}

export type GitProviderKind = "Gitea" | "Github"

export type GitRepo = {
    clone_url: string,
    default_branch: string,
    full_name: string,
    id: string?,
    private: boolean,
}

export type GitRepoPin = {
    id: string,
    is_job: boolean?,
    repo_id: string,
}

export type GitRepoPinResult = {
    error: string?,
    id: string,
    is_job: boolean,
}

export type GitRepoRef = {
    checked_at: string?,
    detail: string?,
    full_name: string?,
    health: GitRepoRefHealth?,
    id: string,
    is_job: boolean,
    name: string,
    repo_id: string?,
    status: GitRepoRefStatus,
    url: string,
}

export type GitRepoRefHealth = "Ok" | "Attention" | "Broken"

export type GitRepoRefStatus = "NotFound" | "Pinned" | "Renamed" | "Ready" | "UrlOnly" | "Unavailable"

export type GitSource = {
    branch: string,
    build_context: string,
    build_stage: string?,
    credentials: string?,
    dockerfile_path: string,
    provider_id: string?,
    repo_id: string?,
    root_path: string,
    submodules: boolean,
    url: string,
    username: string?,
    watch_paths: { string },
}

export type Healthcheck = {
    interval_secs: number,
    kind: HealthcheckKind,
    retries: number,
    start_period_secs: number,
    timeout_secs: number,
}

export type HealthcheckKind = "None" | "Tcp" | "DockerNative" | {
    Http: ({
        expected_status: number,
        path: string,
    })?,
}

export type ImportWarning = {
    code: string,
    message: string,
}

export type InfraAdoptPlan = {
    blockers: { string },
    changes: { string },
    service_id: string,
    unchanged: { string },
}

export type InfraCategory = "Database" | "Broker" | "Storage"

export type InfraDeliveredEnv = {
    key: string,
    source: string,
}

export type InfraFile = {
    content: string,
    path: string,
}

export type InfraItem = {
    category: InfraCategory,
    name: string,
    product: string,
    project_id: string,
    project_ids: { string },
    resource_kind: InfraResourceKind,
    resources: { InfraResource },
    running_by_project: { [string]: { string } }?,
    service_id: string,
    status: string,
}

export type InfraResource = {
    deliver: boolean,
    env_var: string,
    id: string,
    name: string,
    project_id: string,
}

export type InfraResourceKind = "Database" | "Vhost" | "Bucket" | "Instance"

export type IngressDomainRoute = {
    backends: { string },
    domain: string,
    service_id: string,
}

export type IngressPortRoute = {
    backends: { string },
    host_port: number,
    tls: boolean?,
}

export type IngressSnapshot = {
    domains: { IngressDomainRoute },
    ports: { IngressPortRoute },
}

export type Job = {
    compose: string,
    created_at: string,
    description: string?,
    enabled: boolean,
    env_comments: { EnvComment }?,
    env_vars: { EnvVar }?,
    git_source: JobGitSource?,
    id: string,
    last_run_at: string?,
    main_service: string,
    name: string,
    next_run_at: string?,
    project_id: string,
    recurrence: Recurrence?,
    trigger_service_id: string?,
}

export type JobGitSource = {
    branch: string,
    compose_path: string,
    credentials: string?,
    provider_id: string?,
    repo_id: string?,
    url: string,
    username: string?,
}

export type JobRun = {
    exit_code: number?,
    finished_at: string?,
    id: string,
    job_id: string,
    started_at: string,
    success: boolean?,
}

export type JobSummary = {
    job: Job,
    last_run: JobRun?,
    project_name: string,
    trigger_service_name: string?,
    warm: JobWarmStatus?,
}

export type JobWarmStatus = {
    job_id: string,
    reason: string?,
    warm: boolean,
    warmed_at: string?,
    warming: boolean,
}

export type LinkResource = {
    name: string,
    public_read: boolean?,
}

export type LogEntry = {
    line: string,
    stream: LogStream,
    timestamp: string,
}

export type LogExecution = {
    bytes: number,
    container_ids: { string },
    current: boolean,
    deployment_id: string?,
    ended_at: string?,
    image: string?,
    lines: number,
    outcome: string?,
    partial: boolean,
    started_at: string,
}

export type LogHistoryEntry = {
    container_id: string,
    line: string,
    stream: LogStream,
    timestamp: string,
}

export type LogStream = "Stdout" | "Stderr"

export type ManagedContainer = {
    id: string,
    name: string,
    state: string,
}

export type ManagedDatabase = {
    connection_limit: number?,
    connection_url: string,
    created_at: string,
    deliver: boolean?,
    env_var: string,
    id: string,
    name: string,
    project_id: string,
    server_service_id: string,
    statement_timeout_ms: number?,
}

export type ManagedDatabaseCreateReq = {
    connection_limit: number?,
    deliver: boolean?,
    env_var: string?,
    name: string,
    overwrite_env: boolean?,
    project_id: string,
    server_service_id: string,
    skip_env: boolean?,
    statement_timeout_ms: number?,
}

export type ManagedDatabaseUpdateReq = {
    connection_limit: number?,
    env_var: string?,
    id: string,
    overwrite_env: boolean?,
    skip_env: boolean?,
    statement_timeout_ms: number?,
}

export type Migration = {
    created_at: string,
    dest_database_id: string,
    env_var: string,
    id: string,
    log: { string }?,
    project_id: string,
    source_database: string,
    source_service_id: string,
    status: string,
    steps: { MigrationStep },
}

export type MigrationStartReq = {
    dest_database_id: string,
    env_var: string?,
    source_database: string,
    source_service_id: string,
}

export type MigrationStep = {
    detail: string?,
    name: string,
    state: string,
}

export type Notification = {
    body: string,
    created_at: string,
    deliveries: { NotificationDelivery }?,
    due_at: string?,
    id: string,
    link: string?,
    read_at: string?,
    severity: NotificationSeverity,
    source: NotificationSource,
    source_id: string?,
    title: string,
}

export type NotificationDelivery = {
    attempts: number,
    last_error: string?,
    next_attempt_at: string?,
    recipient: string,
    sent_at: string?,
    status: DeliveryStatus,
}

export type NotificationLanguage = "pt-BR" | "en"

export type NotificationSeverity = "info" | "warning" | "critical"

export type NotificationSource = "reminder" | "certificate" | "email"

export type NotificationTemplate = {
    body: string,
    id: string?,
    name: string,
    subject: string,
}

export type PathRule = {
    path_prefix: string,
    port: number?,
    service_id: string,
    strip_prefix: boolean?,
}

export type PlaintextFinding = {
    allowed: boolean?,
    definite: boolean,
    project: string,
    scope: string,
    what: string,
}

export type PlanVar = {
    is_secret: boolean,
    key: string,
    suggested: boolean,
}

export type PortSuggestion = {
    internal: boolean?,
    label: string?,
    port: number,
    sources: { string },
}

export type Project = {
    created_at: string,
    description: string?,
    env_comments: { EnvComment }?,
    env_vars: { EnvVar }?,
    environment: EnvironmentOf?,
    id: string,
    infra_host: boolean?,
    name: string,
}

export type ProjectEnvChoice = "Keep" | "Overwrite" | "ServiceOnly" | "Ignore"

export type ProjectEnvState = "New" | "Same" | "Conflict"

export type ProjectEnvStatus = {
    choice: ProjectEnvChoice,
    is_secret: boolean,
    key: string,
    state: ProjectEnvState,
}

export type QueueItemKind = "Deploy" | "Job" | "Warm"

export type RecoverService = {
    error: string?,
    kind: string,
    latest_backup: string?,
    name: string,
    project: string,
    service_id: string,
    step: string,
}

export type Recurrence = {
    Daily: ({
        hour: number,
        minute: number,
    })?,
    IntervalHours: number?,
    Weekly: ({
        hour: number,
        minute: number,
        weekday: number,
    })?,
}

export type RegistryRepoInfo = {
    created_at: string,
    name: string,
    size_bytes: number,
    tag_count: number,
}

export type RegistryRetentionConfig = {
    enabled: boolean,
    keep_last: number,
}

export type RegistryStatusInfo = {
    blob_count: number,
    domain: string?,
    enabled: boolean,
    port: number,
    repo_count: number,
    retention: RegistryRetentionConfig?,
    storage_bytes: number,
}

export type RegistryTagInfo = {
    digest: string,
    media_type: string,
    size_bytes: number,
    tag: string,
    updated_at: string,
}

export type RegistryTokenInfo = {
    created_at: string,
    last_used_at: string?,
    name: string,
    scope: string,
}

export type Release = {
    created_at: string,
    deployment_id: string,
    id: string,
    image: string,
    image_ref: string?,
    image_status: ReleaseImageStatus?,
    is_current: boolean?,
    number: number,
    project_env: { EnvVar }?,
    promoted_from: string?,
    restored_from_number: number?,
    service_id: string,
    spec: ServiceSpec,
}

export type ReleaseChange = {
    after: string?,
    before: string?,
    field: string,
    scope: string,
}

export type ReleaseDiff = {
    changes: { ReleaseChange },
    from_label: string,
    to_label: string,
}

export type ReleaseImageStatus = "Local" | "Pullable" | "Missing" | "NotApplicable"

export type Reminder = {
    advances: { ReminderAdvance },
    description: string?,
    due_at: string,
    enabled: boolean?,
    every_months: number?,
    handled_through: string?,
    id: string,
    link: string?,
    recipient_ids: { string }?,
    since: string,
    template_id: string?,
    title: string,
    variables: { [string]: string }?,
}

export type ReminderAdvance = {
    amount: number,
    unit: AdvanceUnit,
}

export type ReminderInput = {
    advances: { ReminderAdvance },
    description: string?,
    due_at: string,
    enabled: boolean?,
    every_months: number?,
    link: string?,
    recipient_ids: { string }?,
    template_id: string?,
    title: string,
    variables: { [string]: string }?,
}

export type ReminderPreview = {
    html: string,
    missing_variables: { string },
    subject: string,
    text: string,
    upcoming_alerts: { string },
}

export type ReminderView = {
    next_due_at: string?,
    overdue_at: string?,
    reminder: Reminder,
    upcoming_alerts: { string },
}

export type RemoteEndpoint = {
    host: string,
    kind: RemoteEndpointKind,
    port: number,
}

export type RemoteEndpointKind = "HttpsDomain" | "HttpsHostPort" | "PlainHostPort"

export type RemoteEnvHere = "absent" | "same" | "different"

export type RemoteEnvImportItem = {
    error: string?,
    kind: string,
    name: string,
    outcome: RemoteEnvImportOutcome,
}

export type RemoteEnvImportOutcome = "imported" | "replaced" | "kept" | "failed"

export type RemoteEnvImportPlan = {
    secrets: { RemoteEnvImportSecret },
    variables: { RemoteEnvImportVariable },
}

export type RemoteEnvImportSecret = {
    exists_here: boolean,
    name: string,
    source_scope: string,
}

export type RemoteEnvImportVariable = {
    here: RemoteEnvHere,
    key: string,
    value: EnvVarValue,
}

export type RemoteLink = {
    endpoint: RemoteEndpoint,
    env_names: { [string]: string }?,
    env_prefix: string,
    last_fingerprint: string?,
    remote_project_id: string,
    remote_server_id: string,
    remote_service_id: string,
    remote_service_name: string?,
    secret_name: string?,
}

export type RemoteLinkEnvPreview = {
    name: string,
    secret_name: string?,
    suffix: string,
    value: string?,
}

export type RemoteLinkPlan = {
    endpoint_options: { RemoteEndpoint },
    env: { RemoteLinkEnvPreview },
    link: RemoteLink,
    local_secret_exists: boolean,
    remote_project_name: string,
    remote_server_name: string,
    remote_service_name: string,
    warnings: { string }?,
}

export type RemoteSecretCopyResult = {
    created: boolean,
    fingerprint: string,
    generated_at_source: boolean,
    length: number,
    name: string,
    steps: { string },
}

export type RemoteSecretLocation = {
    project_id: string,
    remote_server_id: string?,
    service_id: string?,
}

export type RemoteServer = {
    address: string,
    created_at: string,
    daemon_version: string?,
    id: string,
    last_checked_at: string?,
    last_error: string?,
    last_status: RemoteServerStatus?,
    name: string,
    scheme: RemoteServerScheme?,
    secrets_public_key: string?,
    supports_remote_network: boolean?,
}

export type RemoteServerScheme = "https" | "http"

export type RemoteServerStatus = "Unknown" | "Reachable" | "Unreachable" | "Unauthorized" | "Unsupported"

export type RemoteServiceSecretCopy = {
    created: boolean?,
    error: string?,
    fingerprint: string?,
    name: string,
    source_scope: string,
}

export type ResourceLimits = {
    cpu_shares: number,
    mem_limit_bytes: number,
}

export type Response = "Ok" | {
    Project: Project,
} | {
    Projects: { Project },
} | {
    Service: Service,
} | {
    Services: { Service },
} | {
    Deployment: Deployment,
} | {
    Deployments: { Deployment },
} | {
    Volumes: { VolumeInfo },
} | {
    ComposeWithVolume: {
        content: string,
        key: string,
    },
} | {
    Routes: { Route },
} | {
    Route: Route,
} | {
    Environments: { EnvironmentSummary },
} | {
    EnvironmentComparison: EnvironmentComparison,
} | {
    Releases: { Release },
} | {
    ReleaseDiff: ReleaseDiff,
} | {
    DeployBatch: { DeployBatchItem },
} | {
    Logs: { LogEntry },
} | {
    LogsHistory: {
        entries: { LogHistoryEntry },
        next_before: string?,
    },
} | {
    LogsExecutions: { LogExecution },
} | {
    LogsExecutionsDeleted: {
        deleted: number,
        freed_bytes: number,
    },
} | {
    BuildLogs: { BuildLogLine },
} | {
    DeploymentSummaries: { DeploymentSummary },
} | {
    DaemonStatus: DaemonStatus,
} | {
    UpdateInfo: UpdateInfo,
} | {
    UpdateProgress: UpdateProgress,
} | {
    AppUpdated: {
        from: string,
        to: string,
    },
} | {
    DeployEngineStatus: DeployEngineSummary,
} | {
    Pong: {
        uptime_secs: number,
    },
} | {
    WebhookUrl: string?,
} | {
    SharedAccessList: { SharedAccess },
} | {
    Infra: { InfraItem },
} | {
    DependencyGraph: DependencyGraph,
} | {
    InfraAdoptPlan: InfraAdoptPlan,
} | {
    InfraDeliveredEnv: { InfraDeliveredEnv },
} | {
    Migration: Migration,
} | {
    Migrations: { Migration },
} | {
    ManagedDatabases: { ManagedDatabase },
} | {
    ConnectionInfo: {
        host: string,
        internal_url: string,
    },
} | {
    DaemonSettings: {
        acme_email: string?,
        mcp_https_url: string?,
        public_base_url: string,
        registry_domain: string?,
    },
} | {
    SecretNames: { string },
} | {
    SecretGenerated: {
        created: boolean,
        fingerprint: string,
        length: number,
        name: string,
    },
} | {
    RemoteServers: { RemoteServer },
} | {
    RemoteServer: RemoteServer,
} | {
    SecretsPublicKey: {
        public_key: string,
    },
} | {
    SecretSealed: {
        envelope: string,
        fingerprint: string,
        length: number,
        name: string,
    },
} | {
    RemoteSecretCopied: RemoteSecretCopyResult,
} | {
    RemoteServiceSecretsCopied: { RemoteServiceSecretCopy },
} | {
    RemoteEnvImportPlan: RemoteEnvImportPlan,
} | {
    RemoteEnvImported: { RemoteEnvImportItem },
} | {
    RemoteLinkPlan: RemoteLinkPlan,
} | {
    StateGit: StateGitStatus,
} | {
    InfraAudit: { PlaintextFinding },
} | {
    InfraFiles: { InfraFile },
} | {
    SecretValue: string,
} | {
    ServiceExportPlan: ServiceExportPlan,
} | {
    ServiceBundleYaml: {
        filename: string,
        yaml: string,
    },
} | {
    ServiceDataPlan: ServiceDataPlan,
} | {
    ServicePortSuggestions: { PortSuggestion },
} | {
    BackupDestination: BackupDestinationView,
} | {
    Notifications: { Notification },
} | {
    Reminders: { ReminderView },
} | {
    Reminder: ReminderView,
} | {
    ReminderPreview: ReminderPreview,
} | {
    ReminderCalendar: {
        content: string,
        filename: string,
    },
} | {
    NotificationTemplates: { NotificationTemplate },
} | {
    NotificationTemplate: NotificationTemplate,
} | {
    EmailSettings: EmailSettingsView,
} | {
    EmailRecipient: EmailRecipient,
} | {
    ServiceBackups: ServiceBackups,
} | {
    ServerRecover: ServerRecoverInfo,
} | {
    ServiceImportReport: ServiceImportReport,
} | {
    GitProviders: { GitProvider },
} | {
    GitProviderInfo: GitProvider,
} | {
    OAuthUrl: string,
} | {
    GitRepos: { GitRepo },
} | {
    GitBranches: { GitBranch },
} | {
    GitRepoRefs: { GitRepoRef },
} | {
    GitRepoPins: { GitRepoPinResult },
} | {
    PruneResult: {
        count: number,
        reclaimed_bytes: number,
    },
} | {
    RuntimeCleanupConfig: {
        config: RuntimeCleanupConfig,
        last_run: RuntimeCleanupLastRun?,
    },
} | {
    EnvBackupSnapshots: { string },
} | {
    RuntimeImages: { RuntimeImageInfo },
} | {
    RuntimeVolumes: { RuntimeVolumeInfo },
} | {
    RuntimeNetworks: { RuntimeNetworkInfo },
} | {
    RuntimeContainers: { RuntimeContainerInfo },
} | {
    StopAllResult: {
        count: number,
    },
} | {
    IngressRoutes: IngressSnapshot,
} | {
    WizardCatalog: {
        brokers: string,
        dbs: string,
        storages: string?,
        templates: string,
    },
} | {
    Snapshot: string,
} | {
    Job: Job,
} | {
    Jobs: { Job },
} | {
    JobSummaries: { JobSummary },
} | {
    JobRun: JobRun,
} | {
    JobRuns: { JobRun },
} | {
    JobLogs: { BuildLogLine },
} | {
    JobWarmStatus: JobWarmStatus,
} | {
    JobWarmRequested: {
        already_warm: boolean,
    },
} | {
    WarmAfterCleanupTargets: WarmAfterCleanupTargets,
} | {
    ServiceWarmStatuses: { ServiceWarmStatus },
} | {
    ServiceWarmRequested: {
        already_warm: boolean,
    },
} | {
    RegistryStatus: RegistryStatusInfo,
} | {
    RegistryRepos: { RegistryRepoInfo },
} | {
    RegistryTags: { RegistryTagInfo },
} | {
    RegistryGcResult: {
        blobs_removed: number,
        bytes_freed: number,
    },
} | {
    RegistryTokenCreated: {
        name: string,
        secret: string,
    },
} | {
    RegistryTokens: { RegistryTokenInfo },
} | {
    RecoveryKey: {
        configured: boolean,
        public_key: string?,
    },
} | {
    RecoveryKeyGenerated: {
        file_base64: string,
        private_key: string,
        public_key: string,
        suggested_filename: string,
        warning: string?,
    },
} | {
    Err: {
        code: string,
        message: string,
    },
}

export type Route = {
    action: RouteAction,
    basic_auth: RouteBasicAuth?,
    domain: string,
    id: string?,
    project_id: string,
    tls: boolean?,
}

export type RouteAction = {
    Forward: ({
        rules: { PathRule },
    })?,
    Redirect: ({
        permanent: boolean,
        to: string,
    })?,
}

export type RouteBasicAuth = {
    password: string?,
    user: string,
}

export type RuntimeCleanupConfig = {
    build_cache: boolean,
    build_cache_older_than_hours: number?,
    containers: boolean,
    enabled: boolean,
    images: boolean,
    images_all: boolean,
    images_older_than_hours: number?,
    last_run_at: string?,
    networks: boolean,
    next_run_at: string?,
    recurrence: Recurrence,
    volumes: boolean,
    volumes_all: boolean,
    warm_after_cleanup: boolean?,
    warm_after_cleanup_choices: { [string]: boolean }?,
}

export type RuntimeCleanupLastRun = {
    at: string,
    results: { RuntimeCleanupResourceResult },
}

export type RuntimeCleanupResourceResult = {
    count: number,
    error: string?,
    reclaimed_bytes: number,
    resource: string,
}

export type RuntimeContainerInfo = {
    id: string,
    image: string,
    managed: boolean,
    name: string,
    project: string?,
    removed_in_git: string?,
    service: string?,
    state: string,
    status: string,
}

export type RuntimeImageInfo = {
    containers: number,
    created: string,
    id: string,
    project: string?,
    service: string?,
    size_bytes: number,
    tags: { string },
}

export type RuntimeNetworkInfo = {
    container_count: number,
    driver: string,
    id: string,
    in_use: boolean,
    name: string,
    project: string?,
    scope: string,
}

export type RuntimeVolumeInfo = {
    driver: string,
    has_backup_policy: boolean?,
    in_use: boolean,
    mountpoint: string,
    name: string,
    orphan_of: string?,
    project: string?,
    ref_count: number,
    service: string?,
    service_id: string?,
    size_bytes: number,
}

export type SecretKind = "Password" | "Hex" | "Base64Url"

export type SecretMoveOp = "EnvToSecret" | "SecretToEnv" | "ServiceSecretToProject" | "ProjectSecretToService" | "EnvServiceToProject" | "EnvProjectToService" | "EnvJobToProject" | "JobSecretToProject"

export type SecretOnExists = "Fail" | "Keep" | "Replace"

export type ServerRecoverInfo = {
    destination_configured: boolean?,
    destination_error: string?,
    message: string?,
    phase: string,
    projects: number?,
    recovery_public_key: string?,
    services: { RecoverService }?,
}

export type Service = {
    compose_project: string?,
    created_at: string,
    id: string,
    live_container_id: string?,
    spec: ServiceSpec,
    status: ServiceStatus,
    updated_at: string,
}

export type ServiceBackups = {
    blocked: string?,
    entries: { BackupEntry },
    last_run: BackupRun?,
    list_error: string?,
    next_run_at: string?,
    policy: BackupPolicy?,
}

export type ServiceDataPlan = {
    blocked: string?,
    encrypt_default: boolean?,
    notes: { string }?,
    parts: { DataPart },
    running: boolean,
    service_name: string,
}

export type ServiceExportPlan = {
    blocked: string?,
    project_env: { PlanVar },
    project_name: string,
    service_env: { PlanVar },
    service_name: string,
}

export type ServiceImportReport = {
    deployed: boolean,
    dry_run: boolean,
    missing_git_provider: string?,
    missing_project_vars: { string },
    missing_secrets: { string },
    missing_service_vars: { string },
    name_conflict: boolean,
    project_env: { ProjectEnvStatus },
    project_name: string,
    service_id: string?,
    service_name: string,
    warnings: { ImportWarning },
}

export type ServiceImportReq = {
    deploy: boolean?,
    drop_domains: boolean?,
    dry_run: boolean?,
    git_provider_id: string?,
    name: string?,
    project_env: { [string]: ProjectEnvChoice }?,
    project_id: string,
    project_vars: { [string]: string }?,
    secrets: { [string]: string }?,
    vars: { [string]: string }?,
    yaml: string,
}

export type ServiceLink = {
    env_names: { [string]: string }?,
    env_prefix: string?,
    resource: LinkResource?,
    service_id: string,
}

export type ServiceSource = {
    Archive: ArchiveSource?,
    Compose: ComposeSource?,
    Git: GitSource?,
    Registry: ({
        image: string,
    })?,
}

export type ServiceSpec = {
    autostart: boolean?,
    depends_on: { string }?,
    description: string?,
    domain: string?,
    domains: { DomainRoute }?,
    env_comments: { EnvComment }?,
    env_vars: { EnvVar },
    healthcheck: Healthcheck,
    host_port: number?,
    links: { ServiceLink }?,
    name: string,
    port: number,
    pre_deploy_job_id: string?,
    pre_deploy_job_ids: { string }?,
    product: string?,
    project_id: string,
    registry_auto_deploy: boolean?,
    remote_links: { RemoteLink }?,
    replicas: number,
    resources: ResourceLimits,
    run_args: { string }?,
    run_command: string?,
    shared: SharedServerConfig?,
    source: ServiceSource,
    tcp_ports: { TcpPortRoute }?,
    tls_enabled: boolean?,
    volumes: { VolumeMount },
}

export type ServiceStatus = "Stopped" | "Stopping" | "Deploying" | "Running" | "Degraded" | "Queued" | {
    Error: string?,
}

export type ServiceWarmStatus = {
    reason: string?,
    service_id: string,
    warm: boolean,
    warmed_at: string?,
    warming: boolean,
}

export type SharedAccess = {
    alias: string?,
    network: string?,
    project_id: string,
    server_service_id: string,
}

export type SharedServerConfig = {
    accept_links: boolean?,
    infra: boolean?,
}

export type StateGitCommit = {
    at: string,
    sha: string,
    subject: string,
}

export type StateGitRejected = {
    reason: string,
    sha: string,
}

export type StateGitRemoved = {
    at: string,
    id: string,
    kind: string,
    name: string,
    project: string,
    sha: string,
}

export type StateGitResolveChoice = "UseRemote" | "UseLocal"

export type StateGitStatus = {
    ahead: number?,
    behind: number?,
    blocked_by_plaintext: number,
    branch: string,
    git_available: boolean,
    incoming_rejected: StateGitRejected?,
    last_commit: StateGitCommit?,
    last_error: string?,
    last_fetch_at: string?,
    last_push_at: string?,
    last_push_ok: boolean?,
    mode: string,
    needs_push: boolean,
    paused_reason: string?,
    pending_deploy: { string }?,
    provider_id: string?,
    recovery_configured: boolean,
    remote: string?,
    removed_in_git: { StateGitRemoved }?,
}

export type StateTransition = {
    at: string,
    from: DeployState,
    message: string?,
    to: DeployState,
}

export type SystemMetricsPoint = {
    cpu_percent: number,
    disk_total_bytes: number,
    disk_used_bytes: number,
    load_avg_1: number,
    load_avg_15: number,
    load_avg_5: number,
    mem_total_bytes: number,
    mem_used_bytes: number,
    server_time: string,
    timestamp: string,
}

export type TcpPortRoute = {
    container_port: number?,
    host_port: number,
    label: string?,
    tls: boolean?,
}

export type UpdateInfo = {
    checked_at: string,
    current_version: string,
    is_update_available: boolean,
    latest_version: string,
    published_at: string?,
    release_url: string,
}

export type UpdateProgress = {
    finished_at: string?,
    is_helper_available: boolean,
    message: string,
    stage: UpdateStage,
    target_version: string?,
}

export type UpdateStage = "Idle" | "Downloading" | "Installing" | "RollingBack" | "Succeeded" | "Failed" | "RolledBack"

export type VolumeInfo = {
    anonymous: boolean?,
    has_backup_policy: boolean?,
    in_use: boolean,
    mounts: { VolumeMountUse }?,
    name: string,
    orphan_of: string?,
    project: string?,
    service: string?,
    service_id: string?,
    size_bytes: number,
}

export type VolumeMount = {
    container_path: string,
    host_path: string,
    read_only: boolean,
}

export type VolumeMountUse = {
    borrowed: boolean?,
    container_path: string,
    project: string,
    service: string,
    service_id: string,
}

export type WarmAfterCleanupTarget = {
    default_warm: boolean,
    id: string,
    kind: WarmTargetKind,
    name: string,
    pre_deploy: boolean,
    project_id: string,
    project_name: string,
    warm: boolean,
}

export type WarmAfterCleanupTargets = {
    cleanup_enabled: boolean,
    targets: { WarmAfterCleanupTarget },
    warm_after_cleanup: boolean,
}

export type WarmTargetKind = "Service" | "Job"

export type WizardCreateReq = {
    app_name: string?,
    db_name: string?,
    expose_external: boolean?,
    id: string?,
    image: string?,
    kind: string,
    name: string,
    password: string?,
    project_id: string?,
    root_password: string?,
    template_values: { string }?,
    use_replica: boolean?,
    user: string?,
}

-- A `Response` como uma tabela só, cada variante um campo opcional (ver
-- `api:fetch`).
export type ResponseFields = {
    AppUpdated: ({
        from: string,
        to: string,
    })?,
    BackupDestination: BackupDestinationView?,
    BuildLogs: { BuildLogLine }?,
    ComposeWithVolume: ({
        content: string,
        key: string,
    })?,
    ConnectionInfo: ({
        host: string,
        internal_url: string,
    })?,
    DaemonSettings: ({
        acme_email: string?,
        mcp_https_url: string?,
        public_base_url: string,
        registry_domain: string?,
    })?,
    DaemonStatus: DaemonStatus?,
    DependencyGraph: DependencyGraph?,
    DeployBatch: { DeployBatchItem }?,
    DeployEngineStatus: DeployEngineSummary?,
    Deployment: Deployment?,
    DeploymentSummaries: { DeploymentSummary }?,
    Deployments: { Deployment }?,
    EmailRecipient: EmailRecipient?,
    EmailSettings: EmailSettingsView?,
    EnvBackupSnapshots: { string }?,
    EnvironmentComparison: EnvironmentComparison?,
    Environments: { EnvironmentSummary }?,
    Err: ({
        code: string,
        message: string,
    })?,
    GitBranches: { GitBranch }?,
    GitProviderInfo: GitProvider?,
    GitProviders: { GitProvider }?,
    GitRepoPins: { GitRepoPinResult }?,
    GitRepoRefs: { GitRepoRef }?,
    GitRepos: { GitRepo }?,
    Infra: { InfraItem }?,
    InfraAdoptPlan: InfraAdoptPlan?,
    InfraAudit: { PlaintextFinding }?,
    InfraDeliveredEnv: { InfraDeliveredEnv }?,
    InfraFiles: { InfraFile }?,
    IngressRoutes: IngressSnapshot?,
    Job: Job?,
    JobLogs: { BuildLogLine }?,
    JobRun: JobRun?,
    JobRuns: { JobRun }?,
    JobSummaries: { JobSummary }?,
    JobWarmRequested: ({
        already_warm: boolean,
    })?,
    JobWarmStatus: JobWarmStatus?,
    Jobs: { Job }?,
    Logs: { LogEntry }?,
    LogsExecutions: { LogExecution }?,
    LogsExecutionsDeleted: ({
        deleted: number,
        freed_bytes: number,
    })?,
    LogsHistory: ({
        entries: { LogHistoryEntry },
        next_before: string?,
    })?,
    ManagedDatabases: { ManagedDatabase }?,
    Migration: Migration?,
    Migrations: { Migration }?,
    NotificationTemplate: NotificationTemplate?,
    NotificationTemplates: { NotificationTemplate }?,
    Notifications: { Notification }?,
    OAuthUrl: string?,
    Ok: boolean?,
    Pong: ({
        uptime_secs: number,
    })?,
    Project: Project?,
    Projects: { Project }?,
    PruneResult: ({
        count: number,
        reclaimed_bytes: number,
    })?,
    RecoveryKey: ({
        configured: boolean,
        public_key: string?,
    })?,
    RecoveryKeyGenerated: ({
        file_base64: string,
        private_key: string,
        public_key: string,
        suggested_filename: string,
        warning: string?,
    })?,
    RegistryGcResult: ({
        blobs_removed: number,
        bytes_freed: number,
    })?,
    RegistryRepos: { RegistryRepoInfo }?,
    RegistryStatus: RegistryStatusInfo?,
    RegistryTags: { RegistryTagInfo }?,
    RegistryTokenCreated: ({
        name: string,
        secret: string,
    })?,
    RegistryTokens: { RegistryTokenInfo }?,
    ReleaseDiff: ReleaseDiff?,
    Releases: { Release }?,
    Reminder: ReminderView?,
    ReminderCalendar: ({
        content: string,
        filename: string,
    })?,
    ReminderPreview: ReminderPreview?,
    Reminders: { ReminderView }?,
    RemoteEnvImportPlan: RemoteEnvImportPlan?,
    RemoteEnvImported: { RemoteEnvImportItem }?,
    RemoteLinkPlan: RemoteLinkPlan?,
    RemoteSecretCopied: RemoteSecretCopyResult?,
    RemoteServer: RemoteServer?,
    RemoteServers: { RemoteServer }?,
    RemoteServiceSecretsCopied: { RemoteServiceSecretCopy }?,
    Route: Route?,
    Routes: { Route }?,
    RuntimeCleanupConfig: ({
        config: RuntimeCleanupConfig,
        last_run: RuntimeCleanupLastRun?,
    })?,
    RuntimeContainers: { RuntimeContainerInfo }?,
    RuntimeImages: { RuntimeImageInfo }?,
    RuntimeNetworks: { RuntimeNetworkInfo }?,
    RuntimeVolumes: { RuntimeVolumeInfo }?,
    SecretGenerated: ({
        created: boolean,
        fingerprint: string,
        length: number,
        name: string,
    })?,
    SecretNames: { string }?,
    SecretSealed: ({
        envelope: string,
        fingerprint: string,
        length: number,
        name: string,
    })?,
    SecretValue: string?,
    SecretsPublicKey: ({
        public_key: string,
    })?,
    ServerRecover: ServerRecoverInfo?,
    Service: Service?,
    ServiceBackups: ServiceBackups?,
    ServiceBundleYaml: ({
        filename: string,
        yaml: string,
    })?,
    ServiceDataPlan: ServiceDataPlan?,
    ServiceExportPlan: ServiceExportPlan?,
    ServiceImportReport: ServiceImportReport?,
    ServicePortSuggestions: { PortSuggestion }?,
    ServiceWarmRequested: ({
        already_warm: boolean,
    })?,
    ServiceWarmStatuses: { ServiceWarmStatus }?,
    Services: { Service }?,
    SharedAccessList: { SharedAccess }?,
    Snapshot: string?,
    StateGit: StateGitStatus?,
    StopAllResult: ({
        count: number,
    })?,
    UpdateInfo: UpdateInfo?,
    UpdateProgress: UpdateProgress?,
    Volumes: { VolumeInfo }?,
    WarmAfterCleanupTargets: WarmAfterCleanupTargets?,
    WebhookUrl: string?,
    WizardCatalog: ({
        brokers: string,
        dbs: string,
        storages: string?,
        templates: string,
    })?,
}

return nil
