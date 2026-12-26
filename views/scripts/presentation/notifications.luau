--!strict
-- presentation/notifications.luau — os textos das notificações e dos
-- lembretes: datas, prazos, antecedências e a situação dos e-mails. Funções
-- puras dos dados do daemon.

local Protocol = require("../types/protocol")

local M = {}

export type AdvanceRow = {
    index: number,
    amount: number,
    unit: Protocol.AdvanceUnit,
    caption: string,
}

export type NoticeRow = {
    id: string,
    heading: string,
    body: string,
    at: string,
    due: string,
    tone: string,
    read: boolean,
    link: string,
    deliveries: string,
    can_retry: boolean,
    can_handle: boolean,
    reminder_id: string,
    due_at: string,
}

export type ReminderRow = {
    id: string,
    heading: string,
    due: string,
    left: string,
    tone: string,
    repeats: string,
    next_alert: string,
    open_due_at: string,
}

--- "26/12/2027 09:00", na hora desta máquina.
function M.moment(timestamp: string?): string
    return date.format(date.to_local(timestamp), i18n.tr("DD/MM/YYYY HH:mm"))
        or ""
end

--- Uma data e uma hora desta máquina como o daemon espera, com o fuso junto
--- ("2027-12-26T09:00:00-03:00").
function M.timestamp(day: string, clock: string): string?
    local at = day .. " " .. clock
    local utc = date.to_utc(at)
    if utc == nil then
        return nil
    end
    local seconds = date.diff_seconds(at, utc) or 0
    local minutes = math.floor(math.abs(seconds) / 60 + 0.5)
    return string.format(
        "%sT%s:00%s%02d:%02d",
        day,
        clock,
        if seconds < 0 then "-" else "+",
        math.floor(minutes / 60),
        minutes % 60
    )
end

--- Quanto falta para `timestamp`, em dias de calendário.
function M.time_left(timestamp: string): string
    local at = date.to_local(timestamp) or timestamp
    local days = date.diff(at, date.today()) or 0
    if (date.diff_seconds(at, date.now(true)) or 0) < 0 then
        return if days == 0
            then i18n.tr("venceu hoje")
            elseif days == -1 then i18n.tr("venceu ontem")
            else string.format(i18n.tr("venceu há %d dias"), -days)
    end
    return if days == 0
        then i18n.tr("vence hoje")
        elseif days == 1 then i18n.tr("vence amanhã")
        else string.format(i18n.tr("faltam %d dias"), days)
end

--- "1 mês antes", "7 dias antes", "na hora".
function M.advance_caption(advance: Protocol.ReminderAdvance): string
    local amount = advance.amount
    if amount == 0 then
        return i18n.tr("na hora")
    end
    local one = amount == 1
    local pattern = if advance.unit == "hours"
        then (if one then "%d hora antes" else "%d horas antes")
        elseif advance.unit == "days" then (if one
            then "%d dia antes"
            else "%d dias antes")
        elseif advance.unit == "weeks" then (if one
            then "%d semana antes"
            else "%d semanas antes")
        else (if one then "%d mês antes" else "%d meses antes")
    return string.format(i18n.tr(pattern), amount)
end

function M.advance_rows(advances: { Protocol.ReminderAdvance }): { AdvanceRow }
    local rows: { AdvanceRow } = json.array({})
    for index, advance in ipairs(advances) do
        table.insert(rows, {
            index = index,
            amount = advance.amount,
            unit = advance.unit,
            caption = M.advance_caption(advance),
        })
    end
    return rows
end

--- As datas dos avisos, separadas por "·".
function M.moments(timestamps: { string }): string
    local parts: { string } = {}
    for _, timestamp in ipairs(timestamps) do
        table.insert(parts, M.moment(timestamp))
    end
    return table.concat(parts, " · ")
end

--- "todo ano", "a cada 3 meses", ou vazio para o que não repete.
function M.repeats(every_months: number?): string
    if every_months == nil then
        return ""
    elseif every_months == 12 then
        return i18n.tr("todo ano")
    elseif every_months == 1 then
        return i18n.tr("todo mês")
    end
    return string.format(i18n.tr("a cada %d meses"), every_months)
end

--- A situação de um e-mail: "Eu: enviado", "Eu: falhou: senha recusada".
function M.delivery(delivery: Protocol.NotificationDelivery): string
    local problem = delivery.last_error
    local status = i18n.tr("na fila")
    if delivery.status == "sent" then
        status = i18n.tr("enviado")
    elseif delivery.status == "canceled" then
        status = i18n.tr("cancelado")
    elseif delivery.status == "failed" then
        status = i18n.tr("falhou: ") .. (problem or "")
    elseif problem ~= nil then
        status = i18n.tr("tentando de novo às ")
            .. M.moment(delivery.next_attempt_at)
            .. " ("
            .. problem
            .. ")"
    end
    return delivery.recipient .. ": " .. status
end

--- O vencimento em aberto de cada lembrete, em instante UTC.
function M.open_dues(views: { Protocol.ReminderView }): { [string]: string }
    local dues: { [string]: string } = {}
    for _, view in ipairs(views) do
        local open_due = date.to_utc(view.overdue_at or view.next_due_at)
        if open_due then
            dues[view.reminder.id] = open_due
        end
    end
    return dues
end

function M.notice_row(
    notification: Protocol.Notification,
    open_dues: { [string]: string }
): NoticeRow
    local lines: { string } = {}
    local can_retry = false
    for _, delivery in ipairs(notification.deliveries or {}) do
        table.insert(lines, M.delivery(delivery))
        can_retry = can_retry or delivery.status == "failed"
    end
    local reminder_id = notification.source_id or ""
    -- "Resolvido" vale enquanto este vencimento estiver em aberto, lida ou
    -- não.
    local can_handle = notification.source == "reminder"
        and notification.due_at ~= nil
        and date.to_utc(notification.due_at) == open_dues[reminder_id]
    local severity = notification.severity
    return {
        id = notification.id,
        heading = notification.title,
        body = notification.body,
        at = M.moment(notification.created_at),
        due = if notification.due_at
            then i18n.tr("Vence em ") .. M.moment(notification.due_at)
            else "",
        tone = if severity == "critical"
            then "bad"
            elseif severity == "warning" then "warn"
            else "info",
        read = notification.read_at ~= nil,
        link = notification.link or "",
        deliveries = table.concat(lines, "\n"),
        can_retry = can_retry,
        can_handle = can_handle,
        reminder_id = reminder_id,
        due_at = notification.due_at or "",
    }
end

function M.reminder_row(view: Protocol.ReminderView): ReminderRow
    local reminder = view.reminder
    local open_due = view.overdue_at or view.next_due_at
    local next_alert = view.upcoming_alerts[1]
    local alert = i18n.tr("nenhum aviso pela frente")
    if reminder.enabled == false then
        alert = i18n.tr("desligado")
    elseif next_alert then
        alert = i18n.tr("próximo aviso em ") .. M.moment(next_alert)
    end
    return {
        id = reminder.id,
        heading = reminder.title,
        due = M.moment(open_due or reminder.due_at),
        left = if open_due
            then M.time_left(open_due)
            else i18n.tr("resolvido"),
        tone = if view.overdue_at
            then "bad"
            elseif open_due == nil or reminder.enabled == false then "muted"
            elseif (date.diff(
                date.to_local(open_due) or open_due,
                date.today()
            ) or 0) <= 7 then "warn"
            else "info",
        repeats = M.repeats(reminder.every_months),
        next_alert = alert,
        open_due_at = open_due or "",
    }
end

--- As variáveis próprias (não as do sistema) que um modelo usa, em ordem.
function M.template_variables(
    template: Protocol.NotificationTemplate
): { string }
    local system = {
        title = true,
        description = true,
        link = true,
        due_date = true,
        due_time = true,
        days_left = true,
        days_left_text = true,
        server_name = true,
    }
    local seen: { [string]: boolean } = {}
    local names: { string } = {}
    for name in
        string.gmatch(
            template.subject .. " " .. template.body,
            "{{%s*([^%s{}]+)%s*}}"
        )
    do
        if not system[name] and not seen[name] then
            seen[name] = true
            table.insert(names, name)
        end
    end
    return names
end

return M
