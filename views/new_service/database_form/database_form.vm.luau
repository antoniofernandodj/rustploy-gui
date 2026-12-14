--!strict
local Stores = require("../../scripts/infra/screen_stores")
return {
    store = Stores.of(Stores.app_form_shared, Stores.database_form),
    state = {
        name = "",
        db_name = "",
        user = "",
        password = "",
        root_password = "",
        use_replica = false,
        expose_external = false,
    },
    reset_on = { "session" },
    init = function(vm: NewServiceDatabaseFormVm)
        vm.db_name = tostring(vm.props.default_db_name or "")
        vm.user = tostring(vm.props.default_user or "")
    end,
    commands = {
        create = function(vm: NewServiceDatabaseFormVm)
            local WizardService =
                require("../../scripts/handlers/services/wizard")
            WizardService.create({
                name = vm.name,
                db_name = vm.db_name,
                user = vm.user,
                password = vm.password,
                root_password = vm.root_password,
                use_replica = vm.use_replica,
                expose_external = vm.expose_external,
            })
        end,
    },
}
