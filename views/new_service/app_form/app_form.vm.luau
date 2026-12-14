--!strict
local Stores = require("../../scripts/infra/screen_stores")
return {
    store = Stores.app_form_shared,
    state = { name = "", app_name = "" },
    -- um comando por caso: o `kind` literal não precisa chegar em vm.props
    commands = {
        create_application = function(vm: NewServiceAppFormVm)
            local WizardService =
                require("../../scripts/handlers/services/wizard")
            WizardService.create({
                name = vm.name,
                app_name = vm.app_name,
            })
        end,
    },
}
