--!strict
local Routes = require("../../scripts/handlers/platform/routes")

return {
    state = {
        row_number = "",
        rule_path = "",
        rule_service = "",
        rule_port = "",
        rule_strip = false,
    },
    reset_on = { "stamp" },
    -- Os valores vêm do script, não de props: na tela, o reinício por `stamp`
    -- chegou a ler as props antigas e apagar o que fora digitado.
    init = function(vm)
        -- Guardado no estado: num componente dentro de `each`, os comandos
        -- recebem `vm.props` vazio no primeiro uso (a init enxerga).
        vm.row_number = tostring(vm.props.rule_number)
        local rule = Routes.rule_at(vm.row_number)
        if rule then
            vm.rule_path = rule.path_prefix
            vm.rule_service = rule.service_id
            vm.rule_port = rule.port
            vm.rule_strip = rule.strip_prefix == true
        end
    end,
    commands = {
        type_path = function(vm, value: string)
            vm.rule_path = value
            Routes.set_rule(vm.row_number, "path_prefix", value)
        end,
        pick_service = function(vm, value: string)
            vm.rule_service = value
            Routes.set_rule(vm.row_number, "service_id", value)
        end,
        type_port = function(vm, value: string)
            vm.rule_port = value
            Routes.set_rule(vm.row_number, "port", value)
        end,
        toggle_strip = function(vm, checked)
            vm.rule_strip = tostring(checked) == "true"
            Routes.set_rule(vm.row_number, "strip_prefix", vm.rule_strip)
        end,
        remove = function(vm)
            Routes.rule_remove(vm.row_number)
        end,
    },
}
