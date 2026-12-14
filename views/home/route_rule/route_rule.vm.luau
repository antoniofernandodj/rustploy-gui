--!strict
-- route_rule.vm.luau — uma linha de caminho do editor de rotas (caminho →
-- serviço:porta). O rascunho de cada linha mora no Model
-- (domain/routes_store); aqui só o estado dos campos.

local Stores = require("../../scripts/infra/screen_stores")
local function store()
    return require("../../scripts/domain/routes_store")
end

return {
    store = Stores.route_rule,
    state = {
        row_number = "",
        rule_path = "",
        rule_service = "",
        rule_port = "",
        rule_strip = false,
    },
    reset_on = { "stamp" },
    -- Os valores vêm do Model, não de props: na tela, o reinício por `stamp`
    -- chegou a ler as props antigas e apagar o que fora digitado.
    init = function(vm: HomeRouteRuleVm)
        -- Guardado no estado: num componente dentro de `each`, os comandos
        -- recebem `vm.props` vazio no primeiro uso (a init enxerga).
        vm.row_number = tostring(vm.props.rule_number)
        local rule = store().rule_at(vm.row_number)
        if rule then
            vm.rule_path = rule.path_prefix
            vm.rule_service = rule.service_id
            vm.rule_port = rule.port
            vm.rule_strip = rule.strip_prefix == true
        end
    end,
    commands = {
        type_path = function(vm: HomeRouteRuleVm, value: string)
            vm.rule_path = value
            store().set_rule(vm.row_number, "path_prefix", value)
        end,
        pick_service = function(vm: HomeRouteRuleVm, value: string)
            vm.rule_service = value
            store().set_rule(vm.row_number, "service_id", value)
        end,
        type_port = function(vm: HomeRouteRuleVm, value: string)
            vm.rule_port = value
            store().set_rule(vm.row_number, "port", value)
        end,
        toggle_strip = function(vm: HomeRouteRuleVm, checked)
            vm.rule_strip = tostring(checked) == "true"
            store().set_rule(vm.row_number, "strip_prefix", vm.rule_strip)
        end,
        remove = function(vm: HomeRouteRuleVm)
            if store().rule_remove(vm.row_number) then
                store().publish_rules(Stores.route_editor)
            end
        end,
    },
}
