--!strict
-- service.vm.luau — os botões da tela; a lógica está nos handlers.

local Protocol = require("../scripts/types/protocol")
local Stores = require("../scripts/infra/screen_stores")
local H = {}

local function projects()
    return require("../scripts/handlers/projects/projects")
end

local function bundle()
    return require("../scripts/handlers/services/bundle")
end

local format = require("../scripts/presentation/format")
local Healthcheck = require("../scripts/domain/healthcheck")

-- O spec chega como prop (JSON, do store `shell`).
local function spec_of(vm: ServiceVm): Protocol.ServiceSpec
    return require("../scripts/domain/service_spec").from_prop(vm.props.spec)
end

local ExecutionLogs =
    require("../scripts/handlers/services/detail/execution_logs")

local function nav()
    return require("../scripts/handlers/shell/nav")
end

local Mod = require("../scripts/handlers/services/services")
local State = require("../scripts/infra/state")

function H.service_lifecycle(command: Protocol.Command, message: string): ()
    local service_id = Stores.selection_service.selected_service
    local api = State.api
    if not api or service_id == "" then
        return
    end
    Stores.advanced_shared_2.set("service_action_message", message)
    local rpc_ok, rpc_response = api:rpc_checked(command)
    if not rpc_ok then
        Stores.advanced_shared_2.set {
            service_action_message = i18n.tr("erro: ") .. rpc_response,
        }
    end
    Mod.fetch_service_detail(service_id)
end

function H.service_deploy(): ()
    Mod.start_deploy(Stores.selection_service.selected_service)
end

function H.service_rebuild(): ()
    Mod.start_deploy(Stores.selection_service.selected_service)
end

function H.service_reload(): ()
    H.service_lifecycle({
        ServiceReload = {
            service_id = Stores.selection_service.selected_service,
        },
    }, i18n.tr("recarregando…"))
end

function H.service_stop(): ()
    local confirmed = confirm {
        title = i18n.tr("Parar serviço?"),
        message = i18n.tr(
            "O tráfego para este serviço será interrompido até um novo deploy."
        ),
        confirm_label = i18n.tr("Parar"),
        destructive = true,
    }

    if not confirmed then
        return
    end

    H.service_lifecycle({
        ServiceStop = {
            service_id = Stores.selection_service.selected_service,
        },
    }, i18n.tr("parando…"))
end

-- Aquece o serviço (constrói a imagem para popular o cache de build) sem
-- fazer deploy: o container no ar não muda. Já quente: o daemon não dispara
-- nada e só avisa. O fim chega em `Event::ServiceWarmChanged`
-- (handlers/shell/stream.luau); o selo acompanha o snapshot. Sem `refresh_now`
-- aqui: o começo também vira `ServiceWarmChanged`, que já atualiza a tela (e
-- `stream` requer este arquivo, então o contrário seria um ciclo).
function H.service_warm(): ()
    local api = State.api
    if not api then
        return
    end
    local service_warm_ok, service_warm_response = api:rpc_checked {
        ServiceWarm = {
            service_id = Stores.selection_service.selected_service,
        },
    }
    if not service_warm_ok then
        toast { message = tostring(service_warm_response), kind = "error" }
        return
    end
    if service_warm_response.ServiceWarmRequested.already_warm then
        toast {
            message = tostring(i18n.tr("Serviço já está aquecido")),
            kind = "success",
        }
    else
        toast {
            message = tostring(i18n.tr("Aquecimento iniciado")),
            kind = "success",
        }
    end
end

return {
    store = Stores.of(
        Stores.advanced_shared_2,
        Stores.service_overview,
        Stores.job_env_panel_shared,
        Stores.service,
        Stores.service_shared,
        Stores.service_shared_2,
        Stores.credential,
        Stores.selection_service,
        Stores.navigation
    ),
    state = {},
    computed = {
        domains = function(vm: ServiceVm)
            return format.domains_json(spec_of(vm))
        end,
        domains_count = function(vm: ServiceVm)
            local spec = spec_of(vm)
            if spec.domains and #spec.domains > 0 then
                return #spec.domains
            end
            return if spec.domain and spec.domain ~= "" then 1 else 0
        end,
        tcp_ports = function(vm: ServiceVm)
            return format.tcp_ports_json(
                spec_of(vm),
                tostring(vm.props.api_url or "")
            )
        end,
        tcp_ports_count = function(vm: ServiceVm)
            return #format.tcp_routes(spec_of(vm))
        end,
        healthcheck_form = function(vm: ServiceVm)
            local healthcheck = spec_of(vm).healthcheck
            if not healthcheck then
                return "{}"
            end
            return json.encode(Healthcheck.form(healthcheck))
        end,
    },
    commands = {
        tab = function(_vm: ServiceVm, tab_name: string)
            nav().tab(tab_name)
        end,
        open_export_window = function(_vm: ServiceVm)
            bundle().open_export_window()
        end,
        open_logs_window = function(_vm: ServiceVm)
            ExecutionLogs.open_live({
                service_id = tostring(
                    Stores.selection_service.selected_service or ""
                ),
                service_name = tostring(Stores.service.service_name),
                api_url = tostring(Stores.api.api_url or ""),
                api_token = tostring(Stores.credential.api_token or ""),
            })
        end,
        service_deploy = function(_vm: ServiceVm)
            H.service_deploy()
        end,
        service_rebuild = function(_vm: ServiceVm)
            H.service_rebuild()
        end,
        service_reload = function(_vm: ServiceVm)
            H.service_reload()
        end,
        service_stop = function(_vm: ServiceVm)
            H.service_stop()
        end,
        copy_container = function(_vm: ServiceVm, value: string)
            copy(value)
            toast {
                message = i18n.tr("Copiado para a área de transferência"),
                kind = "success",
            }
        end,
        service_warm = function(_vm: ServiceVm)
            H.service_warm()
        end,
        open_project = function(_vm: ServiceVm, arg: string)
            projects().open_project(arg)
        end,
    },
}
