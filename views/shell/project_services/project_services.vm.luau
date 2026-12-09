--!strict
-- project_services.vm.luau — os botões da tela; a lógica está nos handlers.

local H = {}

local function projects(): any
    return require("../../scripts/handlers/projects/projects")
end

local function wizard(): any
    return require("../../scripts/handlers/services/wizard")
end

local function nav(): any
    return require("../../scripts/handlers/shell/nav")
end

local State = require("../../scripts/infra/state")

-- Abre a janela "Reordenar serviços" do projeto aberto, semeada com os
-- serviços na ordem atual (a do snapshot, que já é a do `service_order` do
-- project.yml). Ao gravar, a janela emite broadcast("services_reordered") —
-- ver on_broadcast.
function H.open_services_reorder_window(): ()
    local project_id = ctx.selected_project_id or ""
    local items = json.array {}
    for _, last_pair in ipairs(State.last_pairs) do
        if last_pair.svc.spec.project_id == project_id then
            table.insert(items, {
                id = last_pair.svc.id,
                name = last_pair.svc.spec.name,
            })
        end
    end
    if project_id == "" or #items < 2 then
        toast {
            message = tostring(i18n.tr("Nada para reordenar")),
            kind = "info",
        }
        return
    end
    open_window {
        component = "services_reorder",
        size = "440 560",
        decorations = false,
        resizable = false,
        data = {
            api_url = ctx.api_url or "",
            api_token = ctx.api_token or "",
            reorder_project_id = project_id,
            reorder_items = json.encode(items),
        },
    }
end

local Mod = require("../../scripts/handlers/services/services")

-- Botão "Deploy" do projeto: mostra a ordem de tudo e pede aceitar/rejeitar.
function H.project_deploy(): ()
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
            .. Mod.plan_order_text(plan_response.DeployBatch),
        confirm_label = i18n.tr("Aceitar"),
        cancel_label = i18n.tr("Rejeitar"),
    }
    if accepted then
        Mod.run_batch {
            ProjectDeploy = {
                project_id = project_id,
                skip_running = false,
            },
        }
    end
end

return {
    state = {},
    commands = {
        nav_projects = function(_vm)
            nav().nav_projects()
        end,
        project_tab = function(_vm, arg: any)
            nav().project_tab(arg)
        end,
        project_deploy = function(_vm)
            H.project_deploy()
        end,
        open_new_service_window = function(_vm)
            wizard().open_new_service_window()
        end,
        open_services_reorder_window = function(_vm)
            H.open_services_reorder_window()
        end,
        delete_project = function(_vm, arg: any)
            projects().delete_project(arg)
        end,
    },
}
