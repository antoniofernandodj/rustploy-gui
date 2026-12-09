--!strict
--!nolint FunctionUnused
-- handlers/services/detail/lifecycle.luau — ciclo de vida (deploy/reload/stop).
-- Parte de handlers/services/services.luau (a fachada); as funções ficam em `M`
-- (detail/hub.luau), a tabela única que os consumidores e os testes enxergam.

local State = require("../../../infra/state")
local M = require("hub")

local function service_lifecycle(command: any, message: string): ()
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
    M.fetch_service_detail(service_id)
end

-- Deploy de um serviço (a partir de um card / detalhe). Arma deploy_track para
-- o timer decorrido (atualizado pelo snapshot de 2s, via engine.active) e o
-- desfecho (via evento bus DeployStateChanged, ver handlers/shell/stream.luau).
local function deploy_single(requested_service_id: string?): ()
    local service_id = (requested_service_id and requested_service_id ~= "")
            and requested_service_id
        or ctx.selected_service
    local api = State.api
    if not api or not service_id or service_id == "" then
        return
    end
    ctx.service_action_message = i18n.tr("iniciando deploy…")
    ctx.service_action_color = "#58A6FF"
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
        ctx.service_deploy_running = true
        ctx.service_deploy_elapsed = "0s"
        ctx.service_action_message = i18n.tr("deploy iniciado · ")
            .. tostring(deploy_start_response.Deployment.state)
        toast {
            message = tostring(i18n.tr("Deploy iniciado")),
            kind = "success",
        }
    else
        ctx.service_action_message = deploy_start_ok
                and i18n.tr("resposta inesperada")
            or ("erro: " .. deploy_start_response)
        ctx.service_action_color = "#F85149"
        toast {
            message = tostring(
                deploy_start_ok and i18n.tr("resposta inesperada do daemon")
                    or deploy_start_response
            ),
            kind = "error",
        }
    end
    if ctx.selected_service == service_id then
        M.fetch_service_detail(service_id)
    end
end

-- Texto da ordem do plano: "1. db  2. api" (uma linha por serviço, na ordem
-- em que entram na fila).
local function plan_order_text(items: { any }): string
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
local function run_batch(command: any): boolean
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

local function start_deploy(requested_service_id: string?): ()
    local service_id = (requested_service_id and requested_service_id ~= "")
            and requested_service_id
        or ctx.selected_service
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
    local message = plan_order_text(plan_response.DeployBatch)
    local choice = open_dialog("deploy_plan", { message = message })
    if choice == "aceitar" then
        run_batch {
            DeployWithDependencies = {
                service_id = service_id,
                skip_running = false,
            },
        }
        if ctx.selected_service == service_id then
            M.fetch_service_detail(service_id)
        end
    elseif choice == "so" then
        deploy_single(service_id)
    end
end

-- Botão "Deploy" do projeto: mostra a ordem de tudo e pede aceitar/rejeitar.
function M.project_deploy(): ()
    local api = State.api
    local project_id = ctx.selected_project_id
    if not api or not project_id or project_id == "" then
        return
    end
    local plan_ok, plan_response = api:rpc_checked {
        ProjectDeployPlan = {
            project_id = project_id,
            skip_running = false,
        },
    }
    if not plan_ok or not plan_response.DeployBatch then
        toast {
            message = tostring(
                plan_ok and i18n.tr("resposta inesperada do daemon")
                    or plan_response
            ),
            kind = "error",
        }
        return
    end
    if #plan_response.DeployBatch == 0 then
        toast {
            message = tostring(i18n.tr("Nada para deployar")),
            kind = "info",
        }
        return
    end
    local accepted = confirm {
        title = i18n.tr("Deploy do projeto"),
        message = i18n.tr("Ordem em que entram na fila:")
            .. "\n"
            .. plan_order_text(plan_response.DeployBatch),
        confirm_label = i18n.tr("Aceitar"),
        cancel_label = i18n.tr("Rejeitar"),
    }
    if accepted then
        run_batch {
            ProjectDeploy = {
                project_id = project_id,
                skip_running = false,
            },
        }
    end
end

-- Atalho "Deploy" do painel "Em execução": dispara o deploy sem abrir o
-- serviço.
function M.running_deploy(service_id: string): ()
    start_deploy(service_id)
end

function M.service_deploy(): ()
    start_deploy(ctx.selected_service)
end

-- Botão ▶ do cartão do serviço na lista do projeto: o mesmo deploy da tela do
-- serviço, sem abri-la.
function M.service_card_deploy(service_id: string): ()
    start_deploy(service_id)
end

function M.service_rebuild(): ()
    start_deploy(ctx.selected_service)
end

function M.service_reload(): ()
    service_lifecycle({
        ServiceReload = {
            service_id = ctx.selected_service,
        },
    }, i18n.tr("recarregando…"))
end

function M.service_stop(): ()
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

    service_lifecycle({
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
function M.service_warm(): ()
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

return M
