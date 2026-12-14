--!strict
local Filters = require("../../scripts/support/filters")
local Stream = require("../../scripts/handlers/shell/stream")
local Volumes = require("../../scripts/handlers/services/volumes")

return {
    state = { flag_on = false },
    init = function(vm: ComponentsFilterFlagVm)
        vm.flag_on = Filters.on(vm.props.flag)
    end,
    commands = {
        flip = function(vm: ComponentsFilterFlagVm, checked: boolean | string)
            local value = checked == true or checked == "true"
            vm.flag_on = value
            Filters.set(vm.props.flag, value)
            if string.find(vm.props.flag, "^runtime_") then
                Stream.rebuild_lists()
            else
                Volumes.publish()
            end
        end,
    },
}
