--!strict
local Draft = require("../../scripts/domain/job_draft_env")

return {
    state = { position = 0, typed_key = "", typed_value = "" },
    reset_on = { "stamp" },
    init = function(vm: ComponentsNewJobEnvRowVm)
        vm.position = tonumber(vm.props.var_number) or 0
        local key, value = Draft.at(vm.position)
        vm.typed_key = key
        vm.typed_value = value
    end,
    commands = {
        type_key = function(vm: ComponentsNewJobEnvRowVm, value: string)
            vm.typed_key = value
            Draft.set_key(vm.position, value)
        end,
        type_value = function(vm: ComponentsNewJobEnvRowVm, value: string)
            vm.typed_value = value
            Draft.set_value(vm.position, value)
        end,
    },
}
