--!strict
-- connection.vm.luau — os botões da tela; a lógica está nos handlers.

local SnapshotTypes = require("../../scripts/types/snapshot")
local Protocol = require("../../scripts/types/protocol")
local Stores = require("../../scripts/infra/screen_stores")
local H = {}

local Mod = require("../../scripts/handlers/services/services")
local State = require("../../scripts/infra/state")
local format = require("../../scripts/presentation/format")

-- O spec chega como prop (JSON, do store `shell`).
local function spec_of(vm: ServiceConnectionVm): Protocol.ServiceSpec
    return require("../../scripts/domain/service_spec").from_prop(
        vm.props.spec
    )
end

-- Rota primária: a primeira de `domains`, senão o `domain` legado.
local function primary_route(spec: Protocol.ServiceSpec): Protocol.DomainRoute?
    if spec.domains and #spec.domains > 0 then
        return spec.domains[1]
    end
    if spec.domain and spec.domain ~= "" then
        return { domain = spec.domain, tls = spec.tls_enabled == true }
    end
    return nil
end

-- Env do projeto + do serviço (o serviço primeiro: o primeiro match por chave
-- vale).
local function merged_env(spec: Protocol.ServiceSpec): { Protocol.EnvVar }
    local project_env: { Protocol.EnvVar } = {}
    local snap = State.snap
    local projects: { SnapshotTypes.SnapshotProject } = (
        snap and snap.projects
    ) or {}
    for _, project in ipairs(projects) do
        if project.id == spec.project_id then
            project_env = project.env_vars or {}
        end
    end
    local merged: { Protocol.EnvVar } = {}
    for _, env_var in ipairs(spec.env_vars or {}) do
        table.insert(merged, env_var)
    end
    for _, env_var in ipairs(project_env) do
        table.insert(merged, env_var)
    end
    return merged
end

local function external_url(vm: ServiceConnectionVm): string
    local spec = spec_of(vm)
    local route = primary_route(spec)
    return format.external_url(
        route and route.domain or nil,
        route ~= nil and route.tls == true,
        spec.host_port,
        spec.product,
        tostring(vm.props.api_url or ""),
        merged_env(spec)
    )
end

-- Containers reais em execução: o snapshot anexa a lista a cada serviço.
local function running_containers(
    vm: ServiceConnectionVm
): { Protocol.ManagedContainer }
    local service_id = tostring(vm.props.service_id or "")
    local snap = State.snap
    local services: { SnapshotTypes.SnapshotService } = (
        snap and snap.services
    ) or {}
    for _, service in ipairs(services) do
        if service.service and service.service.id == service_id then
            return service.service.containers or {}
        end
    end
    return {}
end

-- A URL calculada do spec, para quando o daemon não responde.
local function fallback_url(vm: ServiceConnectionVm): string
    local spec = spec_of(vm)
    local compose_src = spec.source and spec.source.Compose
    local compose_host = compose_src
            and format.compose_host(
                compose_src.content,
                compose_src.ingress_service
            )
        or nil
    return format.internal_url(
        spec.product,
        format.safe_name(spec.name or ""),
        spec.port,
        compose_host
    )
end

-- A URL interna vem pronta do daemon (host real, usuário/senha/database). A de
-- outro serviço, ainda na tela enquanto a nova não chega, não vale.
local function internal_url(vm: ServiceConnectionVm): string
    local info = vm.connection_info
    if info.status == "error" then
        return fallback_url(vm)
    end
    local data = info.data
    local is_current = data ~= nil
        and data.service_id == tostring(vm.props.service_id or "")
    return if data and is_current then data.internal_url else ""
end

function H.shared_enable(): ()
    Mod.with_spec(function(spec: Protocol.ServiceSpec): ()
        spec.shared = {}
    end)
end

function H.shared_disable(): ()
    if
        tonumber(Stores.databases.service_shared_databases_count)
        and tonumber(Stores.databases.service_shared_databases_count) > 0
    then
        toast {
            message = i18n.tr(
                "Remova os databases deste servidor antes de deixar de "
                    .. "compartilhar"
            ),
            kind = "warning",
        }
        return
    end
    Mod.with_spec(function(spec: Protocol.ServiceSpec): ()
        spec.shared = nil
    end)
end

return {
    store = Stores.of(Stores.connection, Stores.connection_shared),
    state = {},
    queries = {
        connection_info = {
            keys = { "spec", "service_id" },
            run = function(
                vm: ServiceConnectionVm,
                signal: AbortController
            ): { service_id: string, internal_url: string }
                local service_id = tostring(vm.props.service_id or "")
                local api = State.api
                if not api or service_id == "" then
                    error(i18n.tr("sem conexão"), 0)
                end
                local ok, info = api:rpc_checked({
                    ServiceConnectionInfo = { service_id = service_id },
                }, signal)
                if not ok or not info.ConnectionInfo then
                    error(tostring(info), 0)
                end
                return {
                    service_id = service_id,
                    internal_url = info.ConnectionInfo.internal_url,
                }
            end,
        },
    },
    computed = {
        host_port = function(vm: ServiceConnectionVm)
            local port = spec_of(vm).host_port
            return if port then tostring(port) else "—"
        end,
        domain = function(vm: ServiceConnectionVm)
            local route = primary_route(spec_of(vm))
            return if route then route.domain else "—"
        end,
        tls = function(vm: ServiceConnectionVm)
            local route = primary_route(spec_of(vm))
            return if route and route.tls == true
                then "enabled"
                else "disabled"
        end,
        external_url = function(vm: ServiceConnectionVm)
            return external_url(vm)
        end,
        external_url_short = function(vm: ServiceConnectionVm)
            return format.ellipsis(external_url(vm), 20)
        end,
        internal_url = function(vm: ServiceConnectionVm)
            return internal_url(vm)
        end,
        internal_url_short = function(vm: ServiceConnectionVm)
            return format.ellipsis(internal_url(vm), 20)
        end,
        database_kind = function(vm: ServiceConnectionVm)
            return spec_of(vm).product or "—"
        end,
        container_port = function(vm: ServiceConnectionVm)
            return tostring(spec_of(vm).port)
        end,
        containers = function(vm: ServiceConnectionVm)
            return format.containers(running_containers(vm))
        end,
        containers_count = function(vm: ServiceConnectionVm)
            return #running_containers(vm)
        end,
    },
    commands = {
        -- Botões "Copiar": o valor chega pronto (o que a tela mostra,
        -- inteiro).
        copy_value = function(_vm: ServiceConnectionVm, value: string)
            copy(tostring(value or ""))
            toast {
                message = i18n.tr("Copiado para a área de transferência"),
                kind = "success",
            }
        end,
        shared_enable = function(_vm: ServiceConnectionVm)
            H.shared_enable()
        end,
        shared_disable = function(_vm: ServiceConnectionVm)
            H.shared_disable()
        end,
    },
}
