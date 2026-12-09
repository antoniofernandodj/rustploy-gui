--!strict
local Infra = require("../../scripts/handlers/platform/infra")

return {
    state = { choice = "" },
    reset_on = { "session" },
    commands = {
        pick = function(vm, service_id: any)
            vm.choice = tostring(service_id or "")
            Infra.plan(vm.choice)
        end,
    },
}
