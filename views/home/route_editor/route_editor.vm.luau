--!strict
-- route_editor.vm.luau — o editor de uma rota (painel da tela Ingress):
-- projeto, domínio, TLS, caminhos ou redirect e senha. O estado das linhas de
-- caminho e a conversa com o daemon estão em domain/routes_store.

local Stores = require("../../scripts/infra/screen_stores")
local State = require("../../scripts/infra/state")
local function store()
    return require("../../scripts/domain/routes_store")
end

return {
    store = Stores.route_editor,
    state = {
        route_id = "",
        owner_project = "",
        domain_name = "",
        use_tls = true,
        editor_mode = "forward",
        redirect_to = "",
        permanent = true,
        auth_on = false,
        auth_user = "",
        auth_password = "",
    },
    reset_on = { "session" },
    init = function(vm: HomeRouteEditorVm)
        if (State.session.route_editor_seed or "") == "" then
            return
        end
        local seed = json.decode(State.session.route_editor_seed)
        vm.route_id = seed.route_id
        vm.owner_project = seed.owner_project
        vm.domain_name = seed.domain_name
        vm.use_tls = seed.use_tls
        vm.editor_mode = seed.editor_mode
        vm.redirect_to = seed.redirect_to
        vm.permanent = seed.permanent
        vm.auth_on = seed.auth_on
        vm.auth_user = seed.auth_user
        vm.auth_password = ""
    end,
    commands = {
        pick_project = function(vm: HomeRouteEditorVm, project_id: string)
            vm.owner_project = project_id
            local snap = require("../../scripts/infra/state").snap
            Stores.route_rule.set {
                route_service_options = json.array(
                    store().service_options(snap, project_id or "")
                ),
            }
            store().reset_rule_services()
            store().publish_rules(Stores.route_editor)
        end,
        forward = function(vm: HomeRouteEditorVm)
            vm.editor_mode = "forward"
            store().publish_rules(Stores.route_editor)
        end,
        redirect = function(vm: HomeRouteEditorVm)
            vm.editor_mode = "redirect"
        end,
        add_rule = function(_vm: HomeRouteEditorVm)
            store().rule_add()
            store().publish_rules(Stores.route_editor)
        end,
        close = function(_vm: HomeRouteEditorVm)
            Stores.ingress.set { route_editor_open = false }
        end,
        save = function(vm: HomeRouteEditorVm)
            local state = require("../../scripts/infra/state")
            local api = state.api
            if not api then
                return
            end
            local route = store().build_route(vm)
            local problem = store().save(api, route)
            if problem == nil then
                toast {
                    message = string.format(
                        i18n.tr("rota %s salva"),
                        route.domain
                    ),
                    kind = "success",
                }
                Stores.ingress.set { route_editor_open = false }
                store().publish_list(Stores.ingress, api, state.snap)
            else
                Stores.route_editor.set {
                    route_editor_error = problem,
                }
            end
        end,
    },
}
