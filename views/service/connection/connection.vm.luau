--!strict
-- connection.vm.luau — os botões da tela; a lógica está nos handlers.

local Screens = require("../../scripts/infra/screen_stores")
local H = {}

local Mod = require("../../scripts/handlers/services/services")
local State = require("../../scripts/infra/state")
local format = require("../../scripts/presentation/format")

-- O spec chega como prop (JSON, do store `shell`).
local function spec_of(vm: any): any
    local raw = vm.props.spec
    if type(raw) == "string" then
        -- "" na primeira passada: o campo de store que a alimenta ainda não
        -- chegou.
        return if raw == "" then {} else json.decode(raw) or {}
    end
    return raw or {}
end

-- Rota primária: a primeira de `domains`, senão o `domain` legado.
local function primary_route(spec: any): any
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
local function merged_env(spec: any): { any }
    local project_env = {}
    for _, project in ipairs(State.snap and State.snap.projects or {}) do
        if project.id == spec.project_id then
            project_env = project.env_vars or {}
        end
    end
    local merged = {}
    for _, env_var in ipairs(spec.env_vars or {}) do
        table.insert(merged, env_var)
    end
    for _, env_var in ipairs(project_env) do
        table.insert(merged, env_var)
    end
    return merged
end

local function external_url(vm: any): string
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
local function running_containers(vm: any): { any }
    local service_id = tostring(vm.props.service_id or "")
    for _, service in ipairs(State.snap and State.snap.services or {}) do
        if service.service and service.service.id == service_id then
            return service.service.containers or {}
        end
    end
    return {}
end

-- A URL interna vem pronta do daemon (host real, usuário/senha/database); sem
-- resposta, o fallback calculado do spec.
local function load_internal_url(vm: any): ()
    local spec = spec_of(vm)
    local service_id = tostring(vm.props.service_id or "")
    local api = State.api
    if api and service_id ~= "" then
        local info_ok, info = api:rpc {
            ServiceConnectionInfo = { service_id = service_id },
        }
        if info_ok and type(info) == "table" and info.ConnectionInfo then
            vm.internal_url = info.ConnectionInfo.internal_url
            return
        end
    end
    local compose_src = spec.source and spec.source.Compose
    local compose_host = compose_src
            and format.compose_host(
                compose_src.content,
                compose_src.ingress_service
            )
        or nil
    vm.internal_url = format.internal_url(
        spec.product,
        format.safe_name(spec.name or ""),
        spec.port,
        compose_host
    )
end

function H.shared_enable(): ()
    Mod.with_spec(function(spec: any): ()
        spec.shared = {}
    end)
end

function H.shared_disable(): ()
    if
        tonumber(Screens.databases.service_shared_databases_count)
        and tonumber(Screens.databases.service_shared_databases_count) > 0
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
    Mod.with_spec(function(spec: any): ()
        spec.shared = nil
    end)
end

return {
    store = { Screens.connection, Screens.connection_shared },
    state = { internal_url = "" },
    reset_on = { "spec", "service_id" },
    init = function(vm)
        load_internal_url(vm)
    end,
    computed = {
        host_port = function(vm)
            local port = spec_of(vm).host_port
            return if port then tostring(port) else "—"
        end,
        domain = function(vm)
            local route = primary_route(spec_of(vm))
            return if route then route.domain else "—"
        end,
        tls = function(vm)
            local route = primary_route(spec_of(vm))
            return if route and route.tls == true
                then "enabled"
                else "disabled"
        end,
        external_url = function(vm)
            return external_url(vm)
        end,
        external_url_short = function(vm)
            return format.ellipsis(external_url(vm), 20)
        end,
        internal_url_short = function(vm)
            return format.ellipsis(vm.internal_url, 20)
        end,
        database_kind = function(vm)
            return spec_of(vm).product or "—"
        end,
        container_port = function(vm)
            return tostring(spec_of(vm).port)
        end,
        containers = function(vm)
            return format.containers(running_containers(vm))
        end,
        containers_count = function(vm)
            return #running_containers(vm)
        end,
    },
    commands = {
        -- Botões "Copiar": o valor chega pronto (o que a tela mostra,
        -- inteiro).
        copy_value = function(_vm, value: any)
            copy(tostring(value or ""))
            toast {
                message = i18n.tr("Copiado para a área de transferência"),
                kind = "success",
            }
        end,
        shared_enable = function(_vm)
            H.shared_enable()
        end,
        shared_disable = function(_vm)
            H.shared_disable()
        end,
    },
}
