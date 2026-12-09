--!strict
return {
    state = { var_key = "", typed = "" },
    reset_on = { "stamp" },
    init = function(vm)
        -- No estado, e não em `vm.props`: ver home/route_rule.component.gv.
        vm.var_key = "new_service_template_value_"
            .. tostring(vm.props.var_number)
        vm.typed = tostring(ctx[vm.var_key] or "")
    end,
    commands = {
        type_value = function(vm, value: string)
            vm.typed = value
            ctx[vm.var_key] = value
        end,
    },
}
