--!strict
local Stores = require("../../scripts/infra/screen_stores")
local Rows = require("../../scripts/types/rows")
local H = {}

local Mod = require("../../scripts/handlers/services/service_backup")
local State = require("../../scripts/infra/state")

function H.save_policy(values: { [string]: unknown }): ()
    local api = State.api
    local service_id = Stores.selection_service.selected_service or ""
    if not api or service_id == "" then
        return
    end
    local ok, response = api:rpc_checked {
        ServiceBackupPolicySet = {
            service_id = service_id,
            policy = Mod.policy_from_values(values),
        },
    }
    if ok and response.ServiceBackups ~= nil then
        Mod.apply(response.ServiceBackups, true)
        toast {
            message = tostring(i18n.tr("política de backup salva")),
            kind = "success",
        }
    else
        toast { message = tostring(response), kind = "error" }
    end
end

return {
    store = Stores.of(Stores.backup_policy, Stores.job_form_shared),
    state = {
        kinds = json.array({}) :: { Rows.Option },
        enabled = false,
        kind = "daily",
        hours = "6",
        time = "03:00",
        weekday = "0",
        keep = "7",
        stop = true,
    },
    reset_on = { "session" },

    init = function(vm: ServiceBackupPolicyVm)
        vm.kinds = json.array({
            { id = "interval", label = i18n.tr("A cada N horas") },
            { id = "daily", label = i18n.tr("Todo dia") },
            { id = "weekly", label = i18n.tr("Toda semana") },
        })
        vm.enabled = vm.props.saved_enabled == true
        vm.kind = tostring(vm.props.saved_kind or "daily")
        vm.hours = tostring(vm.props.saved_hours or "6")
        vm.time = tostring(vm.props.saved_time or "03:00")
        vm.weekday = tostring(vm.props.saved_weekday or "0")
        vm.keep = tostring(vm.props.saved_keep or "7")
        vm.stop = vm.props.saved_stop ~= false
    end,

    commands = {
        save = function(vm: ServiceBackupPolicyVm)
            H.save_policy {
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
