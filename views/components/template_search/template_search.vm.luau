--!strict
local Wizard = require("../../scripts/handlers/services/wizard")

return {
    state = { term = "" },
    init = function(vm)
        vm.term = Wizard.search_term()
    end,
    commands = {
        type_term = function(vm, value: string)
            vm.term = value
            Wizard.search(value)
        end,
    },
}
