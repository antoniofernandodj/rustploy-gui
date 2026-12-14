--!strict
-- project_services.vm.luau — os botões da tela; a lógica está nos handlers.

local Stores = require("../../scripts/infra/screen_stores")
local H = {}

local function projects()
    return require("../../scripts/handlers/projects/projects")
end

local function nav()
    return require("../../scripts/handlers/shell/nav")
end

local State = require("../../scripts/infra/state")

-- Abre a janela "Reordenar serviços" do projeto aberto, semeada com os
-- serviços na ordem atual (a do snapshot, que já é a do `service_order` do
-- project.yml). Ao gravar, a janela emite broadcast("services_reordered") —
-- ver on_broadcast.
function H.open_services_reorder_window(): ()
    local project_id = Stores.selection_project.selected_project_id or ""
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
            ["store.api.api_url"] = Stores.api.api_url or "",
            ["store.credential.api_token"] = Stores.credential.api_token or "",
            ["store.services_reorder_window.reorder_project_id"] = project_id,
            ["store.services_reorder_window.reorder_items"] = json.encode(
                items
            ),
        },
    }
end

local Mod = require("../../scripts/handlers/services/services")

-- Botão "Deploy" do projeto: mostra a ordem de tudo e pede aceitar/rejeitar.
function H.project_deploy(): ()
    local api = State.api
    local project_id = Stores.selection_project.selected_project_id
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

local WizardMod = require("../../scripts/handlers/services/wizard")

-- Botão "+ Novo serviço" (cabeçalho do projeto): abre o wizard numa JANELA à
-- parte (motor Glacier próprio). O catálogo (dbs/brokers/templates) é buscado
-- AQUI e passado via `data` — buscar no init da janela NÃO funciona: o `init`
-- roda no register do componente e o glacier descarta o `fetch` disparado por
-- ele (só efeitos/streams de AÇÕES despachadas rodam no executor). Este
-- handler é uma ação despachada, então o `fetch` do WizardCatalog resolve
-- normalmente e a janela abre depois, já com o catálogo. Ao criar, a janela
-- envia broadcast("service_created") e se fecha (ver new_service_create).
-- Substitui o antigo fluxo inline (view=new_service), removido do
-- shell.component.gv. `start` opcional ("import"): o ícone de importar do card
-- de serviço abre o wizard direto no passo Importar
-- (`open_new_service_window:import`).
function H.open_new_service_window(start: string?): ()
    local project_id = Stores.selection_project.selected_project_id or ""
    if project_id ~= "" then
        WizardMod.open_wizard(project_id, start or "", false)
    end
end

local Environments = require("../../scripts/handlers/projects/environments")
local ProjectDatabases =
    require("../../scripts/handlers/projects/project_databases")

-- Abas (TabButton dispara `project_tab("services")`).
function H.project_tab(tab_name: string): ()
    Stores.project_services.set("project_tab", tab_name)
    if tab_name == "environments" then
        Environments.load()
    elseif tab_name == "databases" then
        ProjectDatabases.load()
    end
end

return {
    store = Stores.of(
        Stores.job_env_panel_shared,
        Stores.project_jobs_shared,
        Stores.project_secrets_shared,
        Stores.project_services,
        Stores.selection_project
    ),
    state = {},
    commands = {
        nav_projects = function(_vm: ShellProjectServicesVm)
            nav().nav_projects()
        end,
        project_tab = function(_vm: ShellProjectServicesVm, arg: string)
            H.project_tab(arg)
        end,
        project_deploy = function(_vm: ShellProjectServicesVm)
            H.project_deploy()
        end,
        open_new_service_window = function(_vm: ShellProjectServicesVm)
            H.open_new_service_window()
        end,
        open_services_reorder_window = function(_vm: ShellProjectServicesVm)
            H.open_services_reorder_window()
        end,
        delete_project = function(_vm: ShellProjectServicesVm, arg: string)
            projects().delete_project(arg)
        end,
    },
}
