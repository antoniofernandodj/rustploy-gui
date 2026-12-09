--!strict
local Routes = require("../../scripts/handlers/platform/routes")

return {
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
    init = function(vm)
        if (ctx.route_editor_seed or "") == "" then
            return
        end
        local seed = json.decode(ctx.route_editor_seed)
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
        pick_project = function(vm, project_id: string)
            vm.owner_project = project_id
            Routes.project_changed(project_id)
        end,
        forward = function(vm)
            vm.editor_mode = "forward"
            Routes.publish_rules()
        end,
        redirect = function(vm)
            vm.editor_mode = "redirect"
        end,
        add_rule = function(vm)
            Routes.rule_add()
        end,
        close = function(vm)
            ctx.route_editor_open = false
        end,
        save = function(vm)
            Routes.save(vm)
        end,
    },
}
