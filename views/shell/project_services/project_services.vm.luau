--!strict
-- project_services.vm.luau — os botões da tela; a lógica está nos handlers.

local H = {}

local function projects(): any
    return require("../../scripts/handlers/projects/projects")
end

local function lifecycle(): any
    return require("../../scripts/handlers/services/detail/lifecycle")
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
            lifecycle().project_deploy()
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
