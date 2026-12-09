--!strict
local Settings = require("../../scripts/handlers/settings/settings")

return {
    state = { switched = false },
    reset_on = { "owner", "server" },
    init = function(vm)
        vm.switched = tostring(vm.props.server) == "true"
    end,
    commands = {
        flip = function(vm, checked: any)
            Settings.set_service_warm(checked == true or checked == "true")
        end,
    },
}
