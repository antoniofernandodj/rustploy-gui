--!strict
-- ingress.vm.luau — a tela Ingress: abas e a lista de rotas próprias (abrir o
-- editor, apagar). O estado das rotas e das linhas de caminho está em
-- domain/routes_store; o editor em route_editor.vm.

local Protocol = require("../../scripts/types/protocol")
local Stores = require("../../scripts/infra/screen_stores")
local State = require("../../scripts/infra/state")
local H = {}

local function store()
    return require("../../scripts/domain/routes_store")
end

local function state()
    return require("../../scripts/infra/state")
end

-- Recarrega a lista de rotas (depois de apagar).
local function load_routes()
    local api = state().api
    if api then
        store().publish_list(Stores.ingress, api, state().snap)
    end
end

local function open_editor(vm: HomeIngressVm, route: Protocol.Route?)
    local snap = state().snap
    Stores.route_editor.set {
        route_project_options = json.array(store().project_options(snap)),
    }
    Stores.route_editor.set { route_editor_error = "" }
    local form = store().open_form(snap, route)
    Stores.route_editor.set(
        "route_editor_title",
        if route == nil then i18n.tr("Nova rota") else i18n.tr("Editar rota")
    )
    Stores.route_rule.set {
        route_service_options = json.array(
            store().service_options(snap, form.owner_project or "")
        ),
    }
    store().publish_rules(Stores.route_editor)
    State.session.route_editor_seed = json.encode(form)
    vm.editor_session += 1
    Stores.ingress.set { route_editor_open = true }
end

-- Abas da tela Ingress: domains, ports, custom.
function H.ingress_tab(tab_name: string): ()
    Stores.ingress.set("ingress_tab", tab_name)
end

return {
    store = Stores.of(
        Stores.executando_shared,
        Stores.ingress,
        Stores.table_sort
    ),
    state = { editor_session = 0 },
    commands = {
        ingress_tab = function(_vm: HomeIngressVm, arg: string)
            H.ingress_tab(arg)
        end,
        route_new = function(vm: HomeIngressVm)
            open_editor(vm, nil)
        end,
        route_edit = function(vm: HomeIngressVm, route_id: string)
            local route = store().route(route_id)
            if route then
                open_editor(vm, route)
            end
        end,
        route_delete = function(_vm: HomeIngressVm, route_id: string)
            local route = store().route(route_id)
            if not route then
                return
            end
            if
                not confirm {
                    title = string.format(
                        i18n.tr("Apagar a rota de %s?"),
                        route.domain
                    ),
                    message = i18n.tr(
                        "O domínio passa a responder 404 até outra rota ou "
                            .. "serviço assumi-lo."
                    ),
                    confirm_label = i18n.tr("Apagar"),
                    destructive = true,
                }
            then
                return
            end
            local api = state().api
            if not api then
                return
            end
            local problem = store().delete(api, route_id)
            if problem == nil then
                toast {
                    message = string.format(
                        i18n.tr("rota %s apagada"),
                        route.domain
                    ),
                    kind = "success",
                }
                load_routes()
            else
                toast { message = problem, kind = "error" }
            end
        end,
    },
}
