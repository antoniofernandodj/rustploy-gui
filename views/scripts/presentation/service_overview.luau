--!strict
-- presentation/service_overview.luau — o cabeçalho e a aba "Geral" do serviço
-- aberto no Explorador: de onde ele vem, como roda, o que consome e o motivo
-- da última falha. Função pura do snapshot; quem publica é
-- handlers/shell/explorer_detail.luau.

local Protocol = require("../types/protocol")
local SnapshotTypes = require("../types/snapshot")
local Util = require("./util")
local Time = require("./time")
local ServiceDetail = require("./service_detail")
local RepoRefs = require("./repo_refs")

local M = {}

local VALUE_LIMIT = 46
local REASON_LIMIT = 240

type Row = { label: string, value: string }
type ContainerRow = {
    id: string,
    short_id: string,
    name: string,
    state: string,
    tone: string,
}
type Metrics = {
    cpu_percent: number?,
    mem_used_bytes: number?,
    mem_limit_bytes: number?,
}

export type Overview = {
    overview_name: string,
    overview_status: string,
    overview_subtitle: string,
    overview_notice: string,
    overview_notice_detail: string,
    overview_provider: { Row },
    overview_runtime: { Row },
    overview_containers: { ContainerRow },
    overview_cpu: string,
    overview_cpu_percent: number,
    overview_memory: string,
    overview_memory_percent: number,
    overview_memory_limit: string,
    overview_replicas: string,
    overview_replicas_note: string,
    overview_environment_count: number,
}

export type Input = {
    record: SnapshotTypes.SnapshotServiceRecord,
    project_name: string,
    metrics: Metrics?,
    deployments: { Protocol.DeploymentSummary }?,
    repo_ref: RepoRefs.RepoRef?,
}

local function row(label: string, value: string?): Row
    local text = value or ""
    return {
        label = label,
        value = if text == "" then "—" else Util.ellipsis(text, VALUE_LIMIT),
    }
end

-- O último deployment do serviço (a lista do snapshot vem do mais novo para o
-- mais velho, mas não depende disso).
local function last_deployment(input: Input): Protocol.Deployment?
    local last: Protocol.Deployment? = nil
    for _, entry in ipairs(input.deployments or {}) do
        local deployment = entry.deployment
        if
            deployment.service_id == input.record.id
            and (last == nil or deployment.started_at > last.started_at)
        then
            last = deployment
        end
    end
    return last
end

local function source_kind(spec: Protocol.ServiceSpec): string
    local source = spec.source
    if source.Compose then
        return i18n.tr("stack Compose")
    elseif source.Registry then
        return i18n.tr("serviço OCI")
    elseif source.Archive then
        return i18n.tr("serviço de um zip")
    end
    return i18n.tr("serviço Git")
end

local function running_containers(
    record: SnapshotTypes.SnapshotServiceRecord
): number
    local count = 0
    for _, container in ipairs(record.containers or {}) do
        if container.state == "running" then
            count += 1
        end
    end
    return count
end

local function subtitle(input: Input): string
    local record = input.record
    local parts = {
        input.project_name .. " / " .. record.spec.name,
        source_kind(record.spec),
    }
    local container = record.live_container_id or ""
    if container ~= "" then
        table.insert(parts, "container " .. string.sub(container, 1, 12))
    end
    return table.concat(parts, " · ")
end

-- Um cartão por container: o serviço pode ter réplicas, e uma stack Compose,
-- vários.
local function container_rows(
    record: SnapshotTypes.SnapshotServiceRecord
): { ContainerRow }
    local rows: { ContainerRow } = {}
    for _, container in ipairs(record.containers or {}) do
        table.insert(rows, {
            id = container.id,
            short_id = string.sub(container.id, 1, 12),
            name = container.name,
            state = container.state,
            tone = if container.state == "running" then "ok" else "muted",
        })
    end
    return rows
end

local function provider_rows(
    spec: Protocol.ServiceSpec,
    repo_ref: RepoRefs.RepoRef?
): { Row }
    local source = spec.source
    if source.Git then
        local rows = {
            row(i18n.tr("Repositório"), source.Git.url),
            row(i18n.tr("Branch"), source.Git.branch),
            row(i18n.tr("Dockerfile"), source.Git.dockerfile_path),
            row(i18n.tr("Contexto do build"), source.Git.build_context),
        }
        -- Sem conferência (daemon antigo ou recém-iniciado): nada a dizer.
        local reference = RepoRefs.view(repo_ref).reference
        if reference ~= "" then
            table.insert(rows, 2, row(i18n.tr("Referência"), reference))
        end
        return rows
    end
    local kind, detail, build = ServiceDetail.source_summary_parts(source)
    return {
        row(i18n.tr("Origem"), kind),
        row(i18n.tr("Imagem ou pacote"), detail),
        row(i18n.tr("Build"), build),
    }
end

local function runtime_rows(
    record: SnapshotTypes.SnapshotServiceRecord,
    deployment: Protocol.Deployment?
): { Row }
    local spec = record.spec
    local route = Util.domain_routes(spec)[1]
    local port = spec.port or 0
    local volumes = #(spec.volumes or {})
    return {
        row(i18n.tr("Endereço público"), if route then route.domain else ""),
        row(i18n.tr("Porta interna"), if port > 0 then tostring(port) else ""),
        row(
            i18n.tr("Healthcheck"),
            if spec.healthcheck
                then ServiceDetail.healthcheck_summary(spec.healthcheck)
                else ""
        ),
        row(
            i18n.tr("Último deploy"),
            if deployment
                then Time.date_day_month_hour_minute(deployment.started_at)
                else i18n.tr("nunca")
        ),
        row(i18n.tr("Volumes"), tostring(volumes)),
    }
end

local function failure(
    record: SnapshotTypes.SnapshotServiceRecord,
    deployment: Protocol.Deployment?
): string
    local status = record.status
    if type(status) == "table" and status.Error then
        return Util.short_reason(status.Error, REASON_LIMIT)
    end
    if not deployment or deployment.state ~= "Failed" then
        return ""
    end
    local log = deployment.states_log or {}
    local last = log[#log]
    return Util.short_reason(last and last.message or "", REASON_LIMIT)
end

local function percent(used: number, total: number): number
    if total <= 0 then
        return 0
    end
    return math.clamp(math.floor(used / total * 100 + 0.5), 0, 100)
end

--- Os campos do store `service_overview`.
function M.build(input: Input): Overview
    local record = input.record
    local spec = record.spec
    local deployment = last_deployment(input)
    local status_label = Util.status_label_color(record.status)
    local metrics: Metrics = input.metrics or {}
    local cpu = metrics.cpu_percent or 0
    local memory = metrics.mem_used_bytes or 0
    local limit = metrics.mem_limit_bytes
        or (spec.resources and spec.resources.mem_limit_bytes)
        or 0
    local failed = (deployment ~= nil and deployment.state == "Failed")
        or (type(record.status) == "table")
    local running = running_containers(record)
    return {
        overview_name = spec.name,
        overview_status = status_label,
        overview_subtitle = subtitle(input),
        overview_notice = if failed
            then i18n.tr("O último deploy falhou")
            else "",
        overview_notice_detail = if failed
            then failure(record, deployment)
            else "",
        overview_provider = json.array(provider_rows(spec, input.repo_ref)),
        overview_runtime = json.array(runtime_rows(record, deployment)),
        overview_containers = json.array(container_rows(record)),
        overview_cpu = if input.metrics
            then string.format("%.1f%%", cpu)
            else "—",
        overview_cpu_percent = percent(cpu, 100),
        overview_memory = if input.metrics
            then Time.format_bytes(memory)
            else "—",
        overview_memory_percent = percent(memory, limit),
        overview_memory_limit = if limit > 0
            then i18n.tr("limite ") .. Time.format_bytes(limit)
            else i18n.tr("sem limite"),
        overview_replicas = tostring(running) .. " / " .. tostring(
            spec.replicas or 1
        ),
        overview_replicas_note = i18n.tr("containers no ar"),
        overview_environment_count = #(spec.env_vars or {}),
    }
end

return M
