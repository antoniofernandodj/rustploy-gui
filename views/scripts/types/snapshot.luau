--!strict
-- types/snapshot.luau — o snapshot do painel (`Command::Snapshot` e o SSE),
-- com os tipos gerados do daemon (types/protocol.luau). Escrito à mão porque o
-- daemon o monta juntando respostas (`api/http/snapshot.rs`,
-- `build_sections`): cada seção é a carga de uma variante da `Response`, mais
-- dois acréscimos — os nomes dos secrets em cada projeto e os containers em
-- cada serviço. Uma seção falta quando o comando que a alimenta falhou; o SSE
-- manda só as que mudaram.

local Protocol = require("protocol")

export type SnapshotProject = Protocol.Project & {
    secrets: { string }?,
}

export type SnapshotServiceRecord = Protocol.Service & {
    containers: { Protocol.ManagedContainer }?,
}

export type SnapshotService = {
    project_name: string,
    service: SnapshotServiceRecord,
}

-- As não lidas do daemon (domain/notification.rs, NotificationInbox): só anda
-- no snapshot, então não está nos tipos gerados.
export type NotificationInbox = {
    unread: { Protocol.Notification },
    unread_count: number,
}

export type Snapshot = {
    status: Protocol.DaemonStatus?,
    deployments: { Protocol.DeploymentSummary }?,
    projects: { SnapshotProject }?,
    services: { SnapshotService }?,
    update: Protocol.UpdateInfo?,
    dashboard: { Protocol.DashboardProject }?,
    service_warm: { Protocol.ServiceWarmStatus }?,
    repo_refs: { Protocol.GitRepoRef }?,
    runtime_images: { Protocol.RuntimeImageInfo }?,
    runtime_volumes: { Protocol.RuntimeVolumeInfo }?,
    runtime_networks: { Protocol.RuntimeNetworkInfo }?,
    runtime_containers: { Protocol.RuntimeContainerInfo }?,
    jobs: { Protocol.JobSummary }?,
    engine: Protocol.DeployEngineSummary?,
    registry_status: Protocol.RegistryStatusInfo?,
    registry_repos: { Protocol.RegistryRepoInfo }?,
    infra_audit: { Protocol.PlaintextFinding }?,
    state_git: Protocol.StateGitStatus?,
    notifications: NotificationInbox?,
}

return nil
