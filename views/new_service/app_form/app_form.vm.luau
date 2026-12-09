--!strict
return {
    state = { name = "", app_name = "" },
    -- um comando por caso: o `kind` literal não precisa chegar em vm.props
    commands = {
        create_application = function(vm)
            require("../../scripts/handlers/wizard").create({
                name = vm.name,
                app_name = vm.app_name,
            })
        end,
    },
}
