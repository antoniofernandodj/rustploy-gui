--!strict
return {
    state = { picked = "" },
    -- a contagem muda quando o item entra: o campo volta ao vazio
    reset_on = { "service_id", "count" },
    -- um comando por caso: prop literal (`kind = consumer`) não chega em vm.props
    commands = {
        submit_dependency = function(vm)
            require("../../scripts/handlers/services/services").add_picked(
                "dependency",
                vm.picked
            )
        end,
        submit_consumer = function(vm)
            require("../../scripts/handlers/services/services").add_picked(
                "consumer",
                vm.picked
            )
        end,
        submit_pre_deploy = function(vm)
            require("../../scripts/handlers/services/services").add_picked(
                "pre_deploy",
                vm.picked
            )
        end,
    },
}
