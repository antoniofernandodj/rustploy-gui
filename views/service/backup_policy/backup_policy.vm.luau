--!strict
local H = {}

local Mod = require("../../scripts/handlers/services/service_backup")
local State = require("../../scripts/infra/state")
local Helpers = require("../../scripts/support/helpers")
local format = require("../../scripts/presentation/format")

--- O `BackupPolicy` do protocolo (horário em UTC) a partir dos valores do
--- formulário. Pura. `enabled` chega bool (flag tipada no `ctx`) ou texto
--- (formulário antigo) — o `is_true` cobre os dois.
function H.policy_from_values(form: { [string]: any }): any
    local recurrence: any
    if form.kind == "interval" then
        recurrence = { IntervalHours = math.max(1, tonumber(form.hours) or 1) }
    else
        local hour, minute = format.hour_minute_split(form.time)
        if form.kind == "weekly" then
            recurrence = {
                Weekly = {
                    weekday = tonumber(form.weekday) or 0,
                    hour = hour,
                    minute = minute,
                },
            }
        else
            recurrence = { Daily = { hour = hour, minute = minute } }
        end
    end
    return {
        enabled = Helpers.is_true(form.enabled),
        recurrence = recurrence,
        keep = math.max(1, tonumber(form.keep) or 7),
        stop = not Helpers.is_false(form.stop),
    }
end

function H.save_policy(values: any): ()
    local api = State.api
    local service_id = ctx.selected_service or ""
    if not api or service_id == "" then
        return
    end
    local ok, response = api:rpc_checked {
        ServiceBackupPolicySet = {
            service_id = service_id,
            policy = H.policy_from_values(values),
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
