--!strict
-- service.vm.luau — os botões da tela; a lógica está nos handlers.

local H = {}

local function projects(): any
    return require("../scripts/handlers/projects/projects")
end

local function bundle(): any
    return require("../scripts/handlers/services/bundle")
end

local ExecutionLogs = require("../scripts/handlers/services/detail/execution_logs")

local function nav(): any
    return require("../scripts/handlers/shell/nav")
end

local Mod = require("../scripts/handlers/services/services")
local State = require("../scripts/infra/state")

function H.service_lifecycle(command: any, message: string): ()
    local service_id = ctx.selected_service
    local api = State.api
    if not api or service_id == "" then
        return
    end
    ctx.service_action_message = message
    local rpc_ok, rpc_response = api:rpc_checked(command)
    if not rpc_ok then
        ctx.service_action_message = i18n.tr("erro: ") .. rpc_response
    end
    Mod.fetch_service_detail(service_id)
end

function H.service_deploy(): ()
    Mod.start_deploy(ctx.selected_service)
end

function H.service_rebuild(): ()
    Mod.start_deploy(ctx.selected_service)
end

function H.service_reload(): ()
    H.service_lifecycle({
        ServiceReload = {
            service_id = ctx.selected_service,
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
            service_id = ctx.selected_service,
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
        ServiceWarm = { service_id = ctx.selected_service },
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
    state = {},
    commands = {
        nav_infra = function(_vm)
            nav().nav_infra()
        end,
        open_export_window = function(_vm)
            bundle().open_export_window()
        end,
        open_logs_window = function(vm)
            ExecutionLogs.open_live({
                service_id = tostring(vm.ctx.selected_service or ""),
                service_name = tostring(vm.ctx.service_name or ""),
                api_url = tostring(vm.ctx.api_url or ""),
                api_token = tostring(vm.ctx.api_token or ""),
            })
        end,
        service_deploy = function(_vm)
            H.service_deploy()
        end,
        service_rebuild = function(_vm)
            H.service_rebuild()
        end,
        service_reload = function(_vm)
            H.service_reload()
        end,
        service_stop = function(_vm)
            H.service_stop()
        end,
        service_warm = function(_vm)
            H.service_warm()
        end,
        open_project = function(_vm, arg: any)
            projects().open_project(arg)
        end,
    },
}
