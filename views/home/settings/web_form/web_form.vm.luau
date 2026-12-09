--!strict
return {
    state = { email = "", registry_domain = "" },
    reset_on = { "saved_email", "saved_registry_domain" },
    init = function(vm)
        vm.email = tostring(vm.props.saved_email or "")
        vm.registry_domain = tostring(vm.props.saved_registry_domain or "")
    end,
    commands = {
        save = function(vm)
            require("../../../scripts/handlers/settings/settings").save(
                vm.email,
                vm.registry_domain
            )
        end,
    },
}
