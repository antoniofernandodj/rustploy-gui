--!strict
--!nolint FunctionUnused
-- handlers/services/detail/lifecycle.luau — ciclo de vida
-- (deploy/reload/stop). Parte de handlers/services/services.luau (a fachada);
-- as funções ficam em `M` (detail/hub.luau), a tabela única que os
-- consumidores e os testes enxergam.

local Stores = require("../../../infra/screen_stores")
local State = require("../../../infra/state")
local M = require("hub")

-- Deploy de um serviço (a partir de um card / detalhe). Arma deploy_track para
-- o timer decorrido (atualizado pelo snapshot de 2s, via engine.active) e o
-- desfecho (via evento bus DeployStateChanged, ver
-- handlers/shell/stream.luau).
local function deploy_single(requested_service_id: string?): ()
    local service_id = (requested_service_id and requested_service_id ~= "")
            and requested_service_id
        or Stores.selection_service.selected_service
    local api = State.api
    if not api or not service_id or service_id == "" then
        return
    end
    Stores.advanced_shared_2.set {
        service_action_message = i18n.tr("iniciando deploy…"),
    }
    Stores.service.set { service_action_color = "#58A6FF" }
    -- Nome do serviço (para a notificação do SO no desfecho, ver stream.luau):
    -- resolvido agora, do snapshot corrente, pois o evento só traz o
    -- service_id.
    local service_name = ""
    for _, last_pair in ipairs(State.last_pairs) do
        if last_pair.svc.id == service_id then
            service_name = last_pair.svc.spec.name
            break
        end
    end
    local deploy_start_ok, deploy_start_response = api:rpc_checked {
        DeployStart = {
            service_id = service_id,
        },
    }
    if deploy_start_ok and deploy_start_response.Deployment then
        State.deploy_track = {
            service_id = service_id,
            deployment_id = deploy_start_response.Deployment.id,
            running = true,
            name = service_name,
        }
        Stores.service.set {
            service_deploy_running = true,
            service_deploy_elapsed = "0s",
        }
        Stores.advanced_shared_2.set {
            service_action_message = i18n.tr("deploy iniciado · ")
                .. tostring(deploy_start_response.Deployment.state),
        }
        toast {
            message = tostring(i18n.tr("Deploy iniciado")),
            kind = "success",
        }
    else
        Stores.advanced_shared_2.set(
            "service_action_message",
            deploy_start_ok and i18n.tr("resposta inesperada")
                or ("erro: " .. deploy_start_response)
        )
        Stores.service.set { service_action_color = "#F85149" }
        toast {
            message = tostring(
                deploy_start_ok and i18n.tr("resposta inesperada do daemon")
                    or deploy_start_response
            ),
            kind = "error",
        }
    end
    if Stores.selection_service.selected_service == service_id then
        M.fetch_service_detail(service_id)
    end
end

-- Texto da ordem do plano: "1. db  2. api" (uma linha por serviço, na ordem
-- em que entram na fila).
function M.plan_order_text(items: { any }): string
    local lines = {}
    for index, item in ipairs(items) do
        local suffix = ""
        if item.status ~= "Queued" then
            suffix = " (" .. tostring(item.status):lower() .. ")"
        end
        table.insert(
            lines,
            tostring(index) .. ". " .. tostring(item.service_name) .. suffix
        )
    end
    return table.concat(lines, "\n")
end

-- Executa um comando em lote (DeployWithDependencies/ProjectDeploy) e avisa
-- quantos serviços entraram na fila.
function M.run_batch(command: any): boolean
    local api = State.api
    if not api then
        return false
    end
    local batch_ok, batch_response = api:rpc_checked(command)
    if batch_ok and batch_response.DeployBatch then
        local queued = 0
        for _, item in ipairs(batch_response.DeployBatch) do
            if item.status == "Queued" then
                queued += 1
            end
        end
        toast {
            message = tostring(i18n.tr("Deploy na fila: "))
                .. tostring(queued),
            kind = "success",
        }
        return true
    end
    toast {
        message = tostring(
            batch_ok and i18n.tr("resposta inesperada do daemon")
                or batch_response
        ),
        kind = "error",
    }
    return false
end

function M.start_deploy(requested_service_id: string?): ()
    local service_id = (requested_service_id and requested_service_id ~= "")
            and requested_service_id
        or Stores.selection_service.selected_service
    local api = State.api
    if not api or not service_id or service_id == "" then
        return
    end
    local plan_ok, plan_response = api:rpc_checked {
        DeployWithDependenciesPlan = {
            service_id = service_id,
            skip_running = false,
        },
    }
    -- Sem plano utilizável, ou sem dependências: o deploy simples de sempre.
    if
        not plan_ok
        or not plan_response.DeployBatch
        or #plan_response.DeployBatch <= 1
    then
        deploy_single(service_id)
        return
    end
    -- O plano vai (2º argumento) para o corpo do `dialog` declarado em app.gv,
    -- que o lê como {__dialog.message}; `open_dialog` espera o clique e
    -- devolve o `value` do `choice` escolhido ("aceitar" | "so"), ou nil se
    -- rejeitou/fechou.
    local message = M.plan_order_text(plan_response.DeployBatch)
    local choice = open_dialog("deploy_plan", { message = message })
    if choice == "aceitar" then
        M.run_batch {
            DeployWithDependencies = {
                service_id = service_id,
                skip_running = false,
            },
        }
        if Stores.selection_service.selected_service == service_id then
            M.fetch_service_detail(service_id)
        end
    elseif choice == "so" then
        deploy_single(service_id)
    end
end

return M
