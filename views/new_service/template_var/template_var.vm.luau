--!strict
local Stores = require("../../scripts/infra/screen_stores")
local Helpers = require("../../scripts/support/helpers")

-- O que se digitou em cada variável do template (o `create` do assistente lê
-- na ordem declarada): um objeto JSON { idx: valor } no store do formulário.
local function typed_values(): { [string]: string }
    local ok, decoded =
        Helpers.decode_list(Stores.template_form.new_service_template_values)
    return if ok and type(decoded) == "table" then decoded else {}
end

return {
    state = { var_key = "", typed = "" },
    reset_on = { "stamp" },
    init = function(vm: NewServiceTemplateVarVm)
        -- No estado, e não em `vm.props`: ver home/route_rule.component.gv.
        vm.var_key = tostring(vm.props.var_number)
        vm.typed = tostring(typed_values()[vm.var_key] or "")
    end,
    commands = {
        type_value = function(vm: NewServiceTemplateVarVm, value: string)
            vm.typed = value
            local values = typed_values()
            values[vm.var_key] = value
            Stores.template_form.set {
                new_service_template_values = json.encode(values),
            }
        end,
    },
}
