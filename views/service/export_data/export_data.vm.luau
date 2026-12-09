--!strict
return {
    state = { encrypt = false },
    reset_on = { "session" },
    init = function(vm)
        vm.encrypt = tostring(vm.props.encrypt_default) == "true"
    end,
    commands = {
        export = function(vm)
            require("../../scripts/handlers/services/services").export_data(vm.encrypt)
        end,
    },
}
