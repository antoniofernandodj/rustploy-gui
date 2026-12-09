--!strict
local Services = require("../../scripts/handlers/services/services")

return {
    state = { switched = false },
    reset_on = { "owner", "server" },
    init = function(vm)
        vm.switched = tostring(vm.props.server) == "true"
    end,
    commands = {
        flip = function(vm, checked: any)
            Services.accept_links(checked == true or checked == "true")
        end,
    },
}
