--!strict
return {
    state = {
        typed = "",
        delete_volumes = false,
    },
    reset_on = { "session" },
    commands = {
        confirm_destroy = function(vm)
            require("../../scripts/handlers/projects/environments").destroy(
                vm.typed,
                vm.delete_volumes
            )
        end,
    },
}
