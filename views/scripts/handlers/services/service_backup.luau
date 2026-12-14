--!strict
--!nolint FunctionUnused
-- handlers/services/service_backup.luau — aba Dados → "Backup no S3": os
-- backups dos dados do serviço no S3
-- (docs/arquivo/plano-backup-de-dados-para-s3.md, Fase 2). O backup e a
-- restauração rodam em segundo plano no daemon; aqui só se dispara e se
-- acompanha `ServiceBackupList(.last_run)` a cada 3 s enquanto roda. A webui
-- faz o mesmo em `webui/screens/service_detail.js` (`loadBackups`…): mude os
-- dois juntos.

local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local Helpers = require("../../support/helpers")
local format = require("../../presentation/format")

local M = {}

local POLL_MS = 3000
local poll_timer: any = nil

function M.reset(): ()
    if poll_timer then
        poll_timer:cancel()
        poll_timer = nil
    end
    Stores.dados.set {
        data_backups = json.array {},
        data_backups_count = 0,
        data_backup_blocked = "",
        data_backup_list_error = "",
        data_backup_run_label = "",
        data_backup_checks = "",
        data_backup_running = false,
        data_backup_ready = false,
        data_backup_enabled = false,
        data_backup_kind = "daily",
        data_backup_hours = "6",
        data_backup_time = "03:00",
        data_backup_weekday = "0",
        data_backup_keep = "7",
        data_backup_stop = true,
    }
    Stores.backup_policy.set { data_backup_next = "" }
end

--- Uma linha para a última operação: "backup · concluído 11/11 10:00:05 (3
--- MB)" / "· falhou: …".
function M.run_label(run: any): string
    if run == nil then
        return ""
    end
    local what = if run.op == "restore"
        then i18n.tr("restauração")
        else i18n.tr("backup")
    if run.state == "running" then
        return what .. " · " .. i18n.tr("em andamento…")
    end
    if run.state == "failed" then
        return what
            .. " · "
            .. i18n.tr("falhou: ")
            .. tostring(run.error or "")
    end
    local size = ""
    if run.size_bytes ~= nil then
        size = " (" .. format.format_bytes(run.size_bytes) .. ")"
    end
    local finished = format.date_time_full(run.finished_at)
    return what .. " · " .. i18n.tr("concluído") .. " " .. finished .. size
end

--- O formulário (como mora no store: flags bool, campos em texto) a partir da
--- política do daemon. Pura.
function M.form_from_policy(policy: any): { [string]: any }
    local form = {
        enabled = policy ~= nil and policy.enabled == true,
        keep = tostring((policy and policy.keep) or 7),
        stop = policy == nil or policy.stop ~= false,
        kind = "daily",
        hours = "6",
        time = "03:00",
        weekday = "0",
    }
    local rec = policy and policy.recurrence
    if rec ~= nil and rec.IntervalHours ~= nil then
        form.kind = "interval"
        form.hours = tostring(rec.IntervalHours)
    elseif rec ~= nil and rec.Weekly ~= nil then
        form.kind = "weekly"
        form.weekday = tostring(rec.Weekly.weekday)
        form.time = format.hour_minute_join(rec.Weekly.hour, rec.Weekly.minute)
    elseif rec ~= nil and rec.Daily ~= nil then
        form.time = format.hour_minute_join(rec.Daily.hour, rec.Daily.minute)
    end
    return form
end

local function fill_form(policy: any): ()
    local form = M.form_from_policy(policy)
    Stores.dados.set("data_backup_enabled", Helpers.is_true(form.enabled))
    Stores.dados.set("data_backup_keep", form.keep)
    Stores.dados.set("data_backup_stop", form.stop)
    Stores.dados.set("data_backup_kind", form.kind)
    Stores.dados.set("data_backup_hours", form.hours)
    Stores.dados.set("data_backup_time", form.time)
    Stores.dados.set("data_backup_weekday", form.weekday)
    Stores.dados.set(
        "data_backup_session",
        (tonumber(Stores.dados.data_backup_session) or 0) + 1
    )
end

function M.apply(list: any, fill: boolean): ()
    local rows = json.array {}
    for _, entry in ipairs(list.entries or {}) do
        table.insert(rows, {
            key = entry.key,
            when = format.date_time_full(entry.last_modified),
            size = format.format_bytes(entry.size_bytes),
        })
    end
    Stores.dados.set("data_backups", rows)
    Stores.dados.set {
        data_backups_count = #rows,
        data_backup_blocked = list.blocked or "",
        data_backup_list_error = list.list_error or "",
    }
    Stores.dados.set("data_backup_run_label", M.run_label(list.last_run))
    Stores.dados.set {
        data_backup_checks = table.concat(
            (list.last_run and list.last_run.checks) or {},
            "\n"
        ),
        data_backup_running = (
            list.last_run ~= nil and list.last_run.state == "running"
        )
                and true
            or false,
        data_backup_ready = true,
    }
    Stores.backup_policy.set(
        "data_backup_next",
        if list.next_run_at ~= nil
            then format.date_time_full(list.next_run_at)
            else ""
    )
    if fill then
        fill_form(list.policy)
    end
end

--- Lê os backups e a última operação; enquanto roda (e a aba segue aberta)
--- repolla.
function M.load(fill: boolean?): ()
    if poll_timer then
        poll_timer:cancel()
        poll_timer = nil
    end
    local api = State.api
    local service_id = Stores.selection_service.selected_service or ""
    if not api or service_id == "" then
        return
    end
    local ok, response =
        api:rpc_checked { ServiceBackupList = { service_id = service_id } }
    if not ok or type(response) ~= "table" or not response.ServiceBackups then
        return
    end
    M.apply(response.ServiceBackups, fill == true)
    if
        Stores.dados.data_backup_running == true
        and Stores.navigation.tab == "dados"
    then
        poll_timer = after(POLL_MS, function(): ()
            poll_timer = nil
            if
                (Stores.selection_service.selected_service or "")
                == service_id
            then
                M.load(false)
            end
        end)
    end
end

--- O `BackupPolicy` do protocolo (horário em UTC) a partir dos valores do
--- formulário. Pura. `enabled` chega bool (flag tipada no store) ou texto
--- (formulário antigo) — o `is_true` cobre os dois.
function M.policy_from_values(form: { [string]: any }): any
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

return M
