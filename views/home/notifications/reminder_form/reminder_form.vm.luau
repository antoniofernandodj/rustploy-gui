--!strict
-- reminder_form.vm.luau — cria ou edita um lembrete. As datas dos avisos e o
-- e-mail vêm do daemon (`ReminderPreview`), com a mesma função que dispara.

local Protocol = require("../../../scripts/types/protocol")
local Rows = require("../../../scripts/types/rows")
local Stores = require("../../../scripts/infra/screen_stores")
local Helpers = require("../../../scripts/support/helpers")
local Notifications =
    require("../../../scripts/handlers/notifications/notifications")
local Texts = require("../../../scripts/presentation/notifications")

type Vm = HomeNotificationsReminderFormVm
type RecipientRow = { id: string, caption: string, chosen: boolean }
type VariableRow = { key: string, value: string }

-- O modelo que vem no daemon não tem id; o `select` precisa de um.
local DEFAULT_TEMPLATE = "default"

local H = {}

function H.advances(vm: Vm): { Protocol.ReminderAdvance }
    local _, rows = Helpers.decode_list(vm.advances)
    local list: { Protocol.ReminderAdvance } = json.array({})
    for _, row: Texts.AdvanceRow in ipairs(rows) do
        table.insert(list, { amount = row.amount, unit = row.unit })
    end
    return list
end

function H.recipients(vm: Vm): { RecipientRow }
    local _, rows = Helpers.decode_list(vm.recipients)
    return rows
end

function H.variables(vm: Vm): { VariableRow }
    local _, rows = Helpers.decode_list(vm.variables)
    return rows
end

function H.input(vm: Vm): Protocol.ReminderInput?
    local due_at = Texts.timestamp(vm.due_day, vm.due_clock)
    if due_at == nil then
        return nil
    end
    -- A data não mudou: vai como estava, com o fuso de quem cadastrou.
    if
        vm.saved_due_at ~= ""
        and date.compare(due_at, vm.saved_due_at) == 0
    then
        due_at = vm.saved_due_at
    end
    local recipient_ids: { string } = json.array({})
    for _, row in ipairs(H.recipients(vm)) do
        if row.chosen then
            table.insert(recipient_ids, row.id)
        end
    end
    local variables: { [string]: string } = {}
    local has_variables = false
    for _, row in ipairs(H.variables(vm)) do
        variables[row.key] = row.value
        has_variables = true
    end
    return {
        title = Helpers.trim(vm.heading),
        description = Helpers.trim(vm.summary),
        due_at = due_at,
        every_months = if vm.is_recurring
            then math.floor(tonumber(vm.every_months) or 0)
            else nil,
        advances = H.advances(vm),
        recipient_ids = recipient_ids,
        template_id = if vm.template_choice == DEFAULT_TEMPLATE
            then nil
            else vm.template_choice,
        link = Helpers.trim(vm.link_address),
        -- Uma tabela vazia viraria `[]` no JSON.
        variables = if has_variables then variables else nil,
        enabled = vm.is_active == true,
    }
end

--- Confere com o daemon quando os avisos saem e como fica o e-mail.
function H.preview(vm: Vm): ()
    local input = H.input(vm)
    if not input then
        return
    end
    if input.title == "" then
        input.title = "…"
    end
    local response, problem =
        Notifications.fetch { ReminderPreview = { reminder = input } }
    local preview = response and response.ReminderPreview
    if not preview then
        vm.alerts_text = ""
        vm.preview_problem = problem or ""
        return
    end
    vm.alerts_text = Texts.moments(preview.upcoming_alerts)
    vm.email_subject = preview.subject
    vm.email_text = preview.text
    if #preview.missing_variables > 0 then
        vm.preview_problem = i18n.tr("O modelo pede variáveis sem valor: ")
            .. table.concat(preview.missing_variables, ", ")
        if vm.variable_key == "" then
            vm.variable_key = preview.missing_variables[1]
        end
    elseif #preview.upcoming_alerts == 0 then
        vm.preview_problem = i18n.tr("Nenhum aviso pela frente nessa data.")
    else
        vm.preview_problem = ""
    end
end

function H.set_advances(vm: Vm, advances: { Protocol.ReminderAdvance }): ()
    vm.advances = Texts.advance_rows(advances)
    H.preview(vm)
end

function H.add_advance(vm: Vm, amount: number, unit: Protocol.AdvanceUnit): ()
    local advances = H.advances(vm)
    for _, advance in ipairs(advances) do
        if advance.amount == amount and advance.unit == unit then
            return
        end
    end
    table.insert(advances, { amount = amount, unit = unit })
    H.set_advances(vm, advances)
end

--- O que a tela já tem gravado, no caso de editar.
function H.load_reminder(vm: Vm, id: string): Protocol.Reminder?
    local response, problem = Notifications.fetch("ReminderList")
    local found = response and response.Reminders
    if not found then
        vm.failure = problem or ""
        return nil
    end
    local list: { Protocol.ReminderView } = found
    for _, view in ipairs(list) do
        if view.reminder.id == id then
            return view.reminder
        end
    end
    vm.failure = i18n.tr("Este lembrete não existe mais.")
    return nil
end

function H.fill(vm: Vm, reminder: Protocol.Reminder): ()
    local due = date.to_local(reminder.due_at) or ""
    vm.heading = reminder.title
    vm.summary = reminder.description or ""
    vm.saved_due_at = reminder.due_at
    vm.due_day = date.format(due, "YYYY-MM-DD") or vm.due_day
    vm.due_clock = date.format(due, "HH:mm") or vm.due_clock
    vm.is_recurring = reminder.every_months ~= nil
    vm.every_months = tostring(reminder.every_months or 12)
    vm.advances = Texts.advance_rows(reminder.advances)
    vm.link_address = reminder.link or ""
    vm.is_active = reminder.enabled ~= false
    vm.template_choice = reminder.template_id or DEFAULT_TEMPLATE
    local variables: { VariableRow } = json.array({})
    for name, value in pairs(reminder.variables or {}) do
        table.insert(variables, { key = name, value = value })
    end
    table.sort(variables, function(left: VariableRow, right: VariableRow)
        return left.key < right.key
    end)
    vm.variables = variables
end

--- Os destinatários e os modelos cadastrados em Settings → E-mail.
function H.load_email(vm: Vm, chosen: { string }?): ()
    local response = Notifications.fetch("EmailSettingsGet")
    local email = response and response.EmailSettings
    local rows: { RecipientRow } = json.array({})
    local listed: { Protocol.EmailRecipient } = if email
        then email.recipients
        else {}
    for _, recipient in ipairs(listed) do
        table.insert(rows, {
            id = recipient.id,
            caption = recipient.name .. " (" .. recipient.address .. ")",
            chosen = chosen ~= nil and table.find(chosen, recipient.id) ~= nil,
        })
    end
    vm.recipients = rows
    vm.has_recipients = #rows > 0
    local settings = email and email.settings
    vm.is_email_ready = settings ~= nil
        and settings.enabled ~= false
        and #rows > 0

    local template_response = Notifications.fetch("NotificationTemplateList")
    local options: { { value: string, label: string } } = json.array({})
    local templates = template_response
        and template_response.NotificationTemplates
    for _, template in ipairs(templates or {}) do
        local id = template.id or ""
        table.insert(options, {
            value = if id == "" then DEFAULT_TEMPLATE else id,
            label = template.name,
        })
    end
    vm.template_options = options
end

return {
    state = {
        heading = "",
        summary = "",
        due_day = "",
        due_clock = "09:00",
        saved_due_at = "",
        today = "",
        is_day_first = false,
        is_recurring = false,
        every_months = "12",
        advances = json.array({}) :: { Texts.AdvanceRow },
        advance_amount = "15",
        advance_unit = "days",
        advance_day = "",
        unit_options = json.array({}) :: { Rows.ValueOption },
        link_address = "",
        recipients = json.array({}) :: { RecipientRow },
        has_recipients = false,
        is_email_ready = false,
        template_options = json.array({}) :: { Rows.ValueOption },
        template_choice = DEFAULT_TEMPLATE,
        variables = json.array({}) :: { VariableRow },
        variable_key = "",
        variable_value = "",
        is_active = true,
        alerts_text = "",
        preview_problem = "",
        email_subject = "",
        email_text = "",
        is_email_shown = false,
        failure = "",
    },
    reset_on = { "reminder_id" },
    init = function(vm: Vm)
        local today = date.today()
        vm.today = today
        vm.is_day_first = string.find(string.lower(i18n.locale()), "^pt")
            ~= nil
        vm.due_day = date.add(today, { years = 1 }) or today
        vm.unit_options = json.array {
            { value = "hours", label = i18n.tr("horas antes") },
            { value = "days", label = i18n.tr("dias antes") },
            { value = "weeks", label = i18n.tr("semanas antes") },
            { value = "months", label = i18n.tr("meses antes") },
        }
        vm.advances = Texts.advance_rows {
            { amount = 1, unit = "months" },
            { amount = 7, unit = "days" },
            { amount = 0, unit = "hours" },
        }
        local id = tostring(vm.props.reminder_id)
        local reminder: Protocol.Reminder? = nil
        if id ~= "new" then
            reminder = H.load_reminder(vm, id)
            if reminder then
                H.fill(vm, reminder)
            end
        end
        vm.advance_day = vm.due_day
        H.load_email(vm, reminder and reminder.recipient_ids)
        H.preview(vm)
    end,
    commands = {
        pick_day = function(vm: Vm, day: string)
            vm.due_day = day
            H.preview(vm)
        end,
        pick_clock = function(vm: Vm, clock: string)
            vm.due_clock = clock
            H.preview(vm)
        end,
        due_in = function(vm: Vm, months: number | string)
            vm.due_day = date.add(
                date.today(),
                { months = tonumber(months) or 0 }
            ) or vm.due_day
            H.preview(vm)
        end,
        toggle_recurring = function(vm: Vm, checked: boolean | string)
            vm.is_recurring = Helpers.is_true(checked)
            H.preview(vm)
        end,
        add_advance = function(vm: Vm)
            local amount = tonumber(vm.advance_amount)
            if amount == nil or amount < 0 then
                return
            end
            H.add_advance(
                vm,
                math.floor(amount),
                (vm.advance_unit :: unknown) :: Protocol.AdvanceUnit
            )
        end,
        -- O dia escolhido vira "tantos dias antes", para valer também quando
        -- o lembrete repete.
        add_advance_day = function(vm: Vm)
            local days = date.diff(vm.due_day, vm.advance_day) or 0
            if days < 0 then
                toast {
                    message = i18n.tr("Escolha um dia antes do vencimento."),
                    kind = "warning",
                }
                return
            end
            H.add_advance(vm, days, "days")
        end,
        remove_advance = function(vm: Vm, index: number | string)
            local advances = H.advances(vm)
            table.remove(advances, tonumber(index) or 0)
            H.set_advances(vm, advances)
        end,
        toggle_recipient = function(
            vm: Vm,
            id: string,
            checked: boolean | string
        )
            local rows: { RecipientRow } = json.array({})
            for _, row in ipairs(H.recipients(vm)) do
                table.insert(rows, {
                    id = row.id,
                    caption = row.caption,
                    chosen = if row.id == id
                        then Helpers.is_true(checked)
                        else row.chosen,
                })
            end
            vm.recipients = rows
        end,
        pick_template = function(vm: Vm, id: string)
            vm.template_choice = id
            H.preview(vm)
        end,
        add_variable = function(vm: Vm)
            local name = Helpers.trim(vm.variable_key)
            if name == "" then
                return
            end
            local rows: { VariableRow } = json.array({})
            for _, row in ipairs(H.variables(vm)) do
                if row.key ~= name then
                    table.insert(rows, row)
                end
            end
            table.insert(
                rows,
                { key = name, value = Helpers.trim(vm.variable_value) }
            )
            vm.variables = rows
            vm.variable_key = ""
            vm.variable_value = ""
            H.preview(vm)
        end,
        remove_variable = function(vm: Vm, name: string)
            local rows: { VariableRow } = json.array({})
            for _, row in ipairs(H.variables(vm)) do
                if row.key ~= name then
                    table.insert(rows, row)
                end
            end
            vm.variables = rows
            H.preview(vm)
        end,
        show_email = function(vm: Vm)
            H.preview(vm)
            vm.is_email_shown = true
        end,
        cancel = function()
            Stores.notifications.set { notifications_editing = "" }
        end,
        save = function(vm: Vm)
            local input = H.input(vm)
            if not input then
                vm.failure = i18n.tr("Escolha a data do vencimento.")
                return
            end
            local id = tostring(vm.props.reminder_id)
            local command: Protocol.Command = if id == "new"
                then { ReminderCreate = { reminder = input } }
                else { ReminderUpdate = { id = id, reminder = input } }
            local response, problem = Notifications.fetch(command)
            if not response then
                vm.failure = problem or ""
                return
            end
            toast { message = i18n.tr("Lembrete salvo"), kind = "success" }
            Stores.notifications.set { notifications_editing = "" }
            broadcast("notifications_changed")
        end,
    },
}
