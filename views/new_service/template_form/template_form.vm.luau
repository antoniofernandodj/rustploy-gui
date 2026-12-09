--!strict
local Wizard = require("../../scripts/handlers/services/wizard")

return {
    state = { template_title = "" },
    reset_on = { "session" },
    init = function(vm)
        vm.template_title = ctx.new_service_name or ""
    end,
    commands = {
        submit = function(vm)
            Wizard.create({ name = vm.template_title })
        end,
    },
}
