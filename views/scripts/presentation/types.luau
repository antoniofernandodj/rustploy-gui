--!strict
-- presentation/types.luau — tipos compartilhados entre os submódulos
-- fmt_*.luau (as formas dos modelos que chegam via `json.decode` do snapshot
-- da API). `require("types")` (de dentro de format/) + `type X = Types.X` para
-- importar cada tipo.

local Protocol = require("../types/protocol")
export type EnvValue = {
    Secret: string?,
    Plain: string?,
}

export type EnvVar = {
    key: string,
    value: EnvValue,
}

export type EnvComment = {
    before_key: string?,
    text: string,
}

export type DomainRoute = {
    domain: string,
    port: number?,
    tls: boolean,
}

export type TcpPortRoute = {
    host_port: number,
    container_port: number?,
    label: string?,
    -- HTTPS na porta (docs/plano-porta-tcp-com-https.md). nil = não informado.
    tls: boolean?,
}

export type ServiceSpec = {
    name: string,
    description: string?,
    port: number,
    host_port: number?,
    tcp_ports: { TcpPortRoute }?,
    source: any,
    domain: string?,
    tls_enabled: boolean?,
    domains: { { domain: string, port: number?, tls: boolean? } }?,
    project_id: string,
}

export type ManagedContainer = {
    id: string,
    name: string,
    state: string,
}

export type Service = {
    id: string,
    status: string | { Error: string? },
    spec: ServiceSpec,
    live_container_id: string?,
    -- Containers reais em execução (anexado pelo snapshot do daemon).
    containers: { ManagedContainer }?,
}

-- O último ponto de métricas de cada serviço (o bus manda
-- `ContainerMetricsPoint`).
export type MetricEntry = Protocol.ContainerMetricsPoint

export type ServicePair = {
    svc: Service,
    proj: string,
    warm: any?, -- ServiceWarmStatus do snapshot (nil = serviço sem build)
    -- um commit externo (git) mudou o serviço; falta deploy
    pending_deploy: boolean?,
}

export type GridCard = { filler: boolean, [string]: any }

export type MetricsMap = { [string]: MetricEntry }

return {}
