--!strict
-- handlers/notifications/notifications.luau — a tela Notificações: busca as
-- listas no daemon, muda algo nele (com o erro ou a confirmação em toast) e
-- avisa as outras janelas. Settings → E-mail usa os mesmos pedidos.

local Protocol = require("../../types/protocol")
local State = require("../../infra/state")
local Stores = require("../../infra/screen_stores")
local Download = require("../../infra/download")
local Helpers = require("../../support/helpers")
local Presentation = require("../../presentation/notifications")

local M = {}

local PAGE = 50

--- Só busca: devolve a resposta, ou `nil` e o motivo.
function M.fetch(
    command: Protocol.Command,
    signal: AbortController?
): (Protocol.ResponseFields?, string?)
    local api = State.api
    if not api then
        return nil, i18n.tr("sem conexão")
    end
    return api:fetch(command, signal)
end

local function notice_rows(): { Presentation.NoticeRow }
    local _, rows =
        Helpers.decode_list(Stores.notifications.notifications_rows)
    return rows
end

local function publish_inbox(rows: { Presentation.NoticeRow }): ()
    local has_unread = false
    for _, row in ipairs(rows) do
        has_unread = has_unread or not row.read
    end
    Stores.notifications.set {
        notifications_rows = rows,
        notifications_has_unread = has_unread,
    }
end

-- `before` = o id da última linha: acrescenta a página seguinte.
local function load_page(before: string?, limit: number): ()
    local response, problem = M.fetch {
        NotificationList = {
            unread_only = Stores.notifications.notifications_unread_only,
            before = before,
            limit = limit,
        },
    }
    local found = response and response.Notifications
    if not found then
        Stores.notifications.set { notifications_failure = problem or "" }
        return
    end
    local rows: { Presentation.NoticeRow } = json.array({})
    if before then
        for _, row in ipairs(notice_rows()) do
            table.insert(rows, row)
        end
    end
    local reminders = M.fetch("ReminderList")
    local open_dues =
        Presentation.open_dues((reminders and reminders.Reminders) or {})
    local list: { Protocol.Notification } = found
    for _, notification in ipairs(list) do
        table.insert(rows, Presentation.notice_row(notification, open_dues))
    end
    publish_inbox(rows)
    Stores.notifications.set {
        notifications_has_more = #list == limit,
        notifications_failure = "",
    }
end

--- A caixa de entrada, do começo, com tantas linhas quantas já estavam na
--- tela.
function M.load_inbox(): ()
    load_page(nil, math.clamp(#notice_rows(), PAGE, 200))
end

function M.load_more(): ()
    local rows = notice_rows()
    local last = rows[#rows]
    load_page(last and last.id, PAGE)
end

function M.filter_unread(unread_only: boolean): ()
    Stores.notifications.set {
        notifications_unread_only = unread_only,
        notifications_rows = json.array({}),
    }
    M.load_inbox()
end

function M.load_reminders(): ()
    local response, problem = M.fetch("ReminderList")
    local found = response and response.Reminders
    if not found then
        Stores.notifications.set { reminders_failure = problem or "" }
        return
    end
    local list: { Protocol.ReminderView } = found
    local rows: { Presentation.ReminderRow } = json.array({})
    for _, view in ipairs(list) do
        table.insert(rows, Presentation.reminder_row(view))
    end
    Stores.notifications.set { reminders_rows = rows, reminders_failure = "" }
end

--- Refaz a lista que esta janela mostra.
function M.refresh(): ()
    if Stores.navigation.view ~= "notifications" then
        return
    elseif Stores.notifications.notifications_tab == "inbox" then
        M.load_inbox()
    elseif Stores.notifications.notifications_editing == "" then
        M.load_reminders()
    end
end

--- Muda algo no daemon. `nil` = falhou, e o motivo já apareceu.
function M.change(
    command: Protocol.Command,
    message: string?
): Protocol.ResponseFields?
    local response, problem = M.fetch(command)
    if response == nil then
        toast { message = problem or "", kind = "error" }
        return nil
    end
    if message ~= nil then
        toast { message = message, kind = "success" }
    end
    M.refresh()
    broadcast("notifications_changed")
    return response
end

--- "Resolvido": encerra o vencimento `due_at` do lembrete.
function M.mark_handled(id: string, due_at: string): ()
    if
        confirm {
            title = i18n.tr("Marcar como resolvido?"),
            message = string.format(
                i18n.tr(
                    "Os avisos que faltavam para %s não saem mais. Se o "
                        .. "lembrete repete, passa a valer o próximo "
                        .. "vencimento."
                ),
                Presentation.moment(due_at)
            ),
            confirm_label = i18n.tr("Resolvido"),
        }
    then
        M.change(
            { ReminderMarkHandled = { id = id, due_at = due_at } },
            i18n.tr("Marcado como resolvido")
        )
    end
end

--- O lembrete como `.ics`, na pasta Downloads.
function M.save_calendar(id: string): ()
    local response, problem = M.fetch { ReminderCalendar = { id = id } }
    local calendar = response and response.ReminderCalendar
    if not calendar then
        toast { message = problem or "", kind = "error" }
        return
    end
    local saved, where = Download.save(
        calendar.filename,
        calendar.content,
        i18n.tr("Salvar o arquivo de calendário")
    )
    toast {
        message = if saved then i18n.tr("salvo em ") .. where else where,
        kind = if saved then "success" else "error",
    }
end

return M
