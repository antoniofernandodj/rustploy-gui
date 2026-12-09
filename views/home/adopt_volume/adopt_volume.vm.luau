--!strict
return {
    state = { service = "", target = "" },
    reset_on = { "session" },
    commands = {
        mount = function(vm)
            require("../../scripts/handlers/volumes").adopt(
                vm.service,
                vm.target
            )
        end,
    },
}
