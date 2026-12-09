--!strict
return {
    state = { project = "", name = "" },
    reset_on = { "service_id" },
    commands = {
        grant = function(vm)
            if
                require("../../scripts/handlers/infra").grant(
                    vm.project,
                    vm.name
                )
            then
                vm:reset("name")
            end
        end,
    },
}
