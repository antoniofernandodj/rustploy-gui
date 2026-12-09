--!strict
return {
    state = { name = "" },
    commands = {
        create = function(vm)
            if
                require("../../scripts/handlers/projects/environments").create(vm.name)
            then
                vm:reset("name")
            end
        end,
    },
}
