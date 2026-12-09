--!strict
return {
    state = {
        enabled = false,
        kind = "daily",
        hours = "6",
        time = "03:00",
        weekday = "0",
        keep = "7",
        stop = true,
    },
    reset_on = { "session" },

    init = function(vm)
        vm.enabled = tostring(vm.props.saved_enabled) == "true"
        vm.kind = tostring(vm.props.saved_kind or "daily")
        vm.hours = tostring(vm.props.saved_hours or "6")
        vm.time = tostring(vm.props.saved_time or "03:00")
        vm.weekday = tostring(vm.props.saved_weekday or "0")
        vm.keep = tostring(vm.props.saved_keep or "7")
        vm.stop = tostring(vm.props.saved_stop) ~= "false"
    end,

    commands = {
        save = function(vm)
            require("../../scripts/handlers/services/service_backup").save_policy {
                enabled = vm.enabled,
                kind = vm.kind,
                hours = tostring(vm.hours),
                time = vm.time,
                weekday = tostring(vm.weekday),
                keep = tostring(vm.keep),
                stop = vm.stop,
            }
        end,
    },
}
