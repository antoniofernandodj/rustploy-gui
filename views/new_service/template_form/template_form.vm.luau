--!strict
local Stores = require("../../scripts/infra/screen_stores")
local State = require("../../scripts/infra/state")
local WizardService = require("../../scripts/handlers/services/wizard")

return {
    store = Stores.template_form,
    state = { template_title = "" },
    reset_on = { "session" },
    init = function(vm: NewServiceTemplateFormVm)
        vm.template_title = State.session.new_service_name or ""
    end,
    commands = {
        submit = function(vm: NewServiceTemplateFormVm)
            WizardService.create({ name = vm.template_title })
        end,
    },
}
