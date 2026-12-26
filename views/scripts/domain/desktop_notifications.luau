--!strict
-- As notificações do sininho. As que nascem no app (deploy, git, versão nova)
-- ficam gravadas aqui, por servidor. As do daemon (lembretes, certificado,
-- e-mail) são dele: chegam no snapshot, e o app só guarda o que já exibiu.
local Stores = require("../infra/screen_stores")
local State = require("../infra/state")
local Protocol = require("../types/protocol")
local SnapshotTypes = require("../types/snapshot")

local M = {}

--- O que o clique na notificação abre: a visão de um mini-app e o alvo dela
--- (ver mini_apps.luau → Request.target).
export type Destination = { view: string, target: string }

export type Notification = {
    id: string,
    title: string,
    body: string,
    at: string,
    read: boolean,
    -- Falta nas gravadas por versões antigas.
    destination: Destination?,
}

--- As mais antigas saem quando a lista passa disto.
local LIMIT = 100

local function key(prefix: string): string
    local address = tostring(Stores.api.api_url or "servidor")
    return prefix .. ":" .. string.gsub(address, "[^%w%-_.]", "_")
end

local function records(): { Notification }
    local saved = storage.get(key("desktop_notifications"))
    return if type(saved) == "table" then saved else {}
end

local function save(saved: { Notification }): ()
    storage.set(key("desktop_notifications"), saved)
    M.refresh()
end

-- As não lidas do daemon, do último snapshot. `address` impede que as de um
-- servidor apareçam no sininho de outro.
type ServerInbox = { address: string, items: { Notification }, count: number }
local server: ServerInbox = { address = "", items = {}, count = 0 }

local function server_inbox(): ServerInbox
    return if server.address == Stores.api.api_url
        then server
        else { address = "", items = {}, count = 0 }
end

--- Publica só as **não lidas**, locais e do daemon, da mais nova para a mais
--- antiga: ao abrir a interface, o que já foi lido não volta. As locais lidas
--- continuam gravadas (o `add` usa o id delas para não avisar de novo do mesmo
--- evento), mas não aparecem.
function M.refresh(): ()
    local unread: { Notification } = {}
    for _, item in ipairs(records()) do
        if item.read ~= true then
            table.insert(unread, item)
        end
    end
    local inbox = server_inbox()
    local total = #unread + inbox.count
    for _, item in ipairs(inbox.items) do
        table.insert(unread, item)
    end
    table.sort(unread, function(left: Notification, right: Notification)
        if left.at == right.at then
            return left.id > right.id
        end
        return left.at > right.at
    end)
    Stores.desktop.set {
        desktop_notifications = json.array(unread),
        desktop_unread_count = total,
        desktop_notification_total = total,
    }
end

--- Guarda uma notificação. `false` se já havia uma com este id.
function M.add(
    id: string,
    title: string,
    body: string,
    destination: Destination?
): boolean
    local saved = records()
    for _, item in ipairs(saved) do
        if item.id == id then
            return false
        end
    end
    table.insert(saved, 1, {
        id = id,
        title = title,
        body = body,
        at = date.now(false),
        read = false,
        destination = destination,
    })
    while #saved > LIMIT do
        table.remove(saved)
    end
    save(saved)
    return true
end

local function show(title: string, body: string): ()
    notify {
        title = title,
        body = body,
        app_name = "Rustploy",
        icon = "rustploy-gui",
    }
end

--- `add`, e também um aviso do sistema operacional quando ela é nova.
function M.alert(
    id: string,
    title: string,
    body: string,
    destination: Destination?
): ()
    if M.add(id, title, body, destination) then
        show(title, body)
    end
end

--- Pede ao daemon para marcar como lidas. Elas somem na hora, com o que sobra
--- em `remaining`, e voltam se ele recusar.
local function mark_read_on_server(
    command: Protocol.Command,
    remaining: ServerInbox
): ()
    local before = server
    server = remaining
    M.refresh()
    local api = State.api
    if not api then
        return
    end
    local _, problem = api:fetch(command)
    if problem ~= nil then
        if server == remaining then
            server = before
            M.refresh()
        end
        toast { message = problem, kind = "error" }
        return
    end
    broadcast("notifications_changed")
end

--- Marca todas como lidas, as locais e as do daemon.
function M.mark_all_read(): ()
    local saved = records()
    for _, item in ipairs(saved) do
        item.read = true
    end
    save(saved)
    if server_inbox().count > 0 then
        mark_read_on_server(
            "NotificationMarkAllRead",
            { address = server.address, items = {}, count = 0 }
        )
    end
end

--- Marca como lida e devolve o destino, se ela tiver um.
function M.mark_read(id: string): Destination?
    local inbox = server_inbox()
    for index, item in ipairs(inbox.items) do
        if item.id == id then
            local items = table.clone(inbox.items)
            table.remove(items, index)
            mark_read_on_server(
                { NotificationMarkRead = { ids = json.array { id } } },
                {
                    address = inbox.address,
                    items = items,
                    count = inbox.count - 1,
                }
            )
            return item.destination
        end
    end
    local saved = records()
    for _, item in ipairs(saved) do
        if item.id == id then
            item.read = true
            save(saved)
            return item.destination
        end
    end
    return nil
end

-- Onde se resolve o que a notificação do daemon diz.
local function server_destination(
    notification: Protocol.Notification
): Destination
    if
        notification.source == "email"
        and notification.source_id == "check"
    then
        return { view = "settings", target = "email" }
    end
    return { view = "notifications", target = "inbox" }
end

local function server_body(notification: Protocol.Notification): string
    if not notification.due_at then
        return notification.body
    end
    local due = date.format(
        date.to_local(notification.due_at),
        i18n.tr("DD/MM/YYYY HH:mm")
    ) or ""
    local deadline = i18n.tr("Vence em ") .. due .. "."
    return if notification.body == ""
        then deadline
        else deadline .. " " .. notification.body
end

--- Com mais avisos novos que isto de uma vez, sai um só, resumido.
local SUMMARY_ABOVE = 3

--- As não lidas do daemon, a cada snapshot. Mostra uma vez cada id que este
--- app ainda não exibiu. Um daemon antigo não manda a seção.
function M.track_server(inbox: SnapshotTypes.NotificationInbox?): ()
    if inbox == nil then
        return
    end
    local storage_key = key("desktop_server_shown")
    local saved = storage.get(storage_key)
    local shown: { [string]: boolean } = if type(saved) == "table"
        then saved
        else {}
    -- Só quem ainda está no snapshot continua lembrado. Com a lista cortada,
    -- quem ficou de fora ainda pode voltar.
    local is_cut = inbox.unread_count > #inbox.unread
    local kept: { [string]: boolean } = if is_cut
        then table.clone(shown)
        else {}
    local items: { Notification } = {}
    local fresh: { Notification } = {}
    for _, notification in ipairs(inbox.unread) do
        local item: Notification = {
            id = notification.id,
            title = notification.title,
            body = server_body(notification),
            at = date.format(
                date.to_local(notification.created_at),
                "YYYY-MM-DD HH:mm"
            ) or "",
            read = false,
            destination = server_destination(notification),
        }
        table.insert(items, item)
        kept[item.id] = true
        if not shown[item.id] then
            table.insert(fresh, item)
        end
    end
    server = {
        address = Stores.api.api_url,
        items = items,
        count = math.max(inbox.unread_count, #items),
    }
    storage.set(storage_key, kept)
    M.refresh()
    if #fresh > SUMMARY_ABOVE then
        show(
            "Rustploy",
            string.format(i18n.tr("Você tem %d avisos novos."), #fresh)
        )
        return
    end
    for index = #fresh, 1, -1 do
        show(fresh[index].title, fresh[index].body)
    end
end

--- O problema do git, a cada snapshot ("" = nenhum). Avisa quando ele começa,
--- e de novo se voltar depois de resolvido. O último avisado fica gravado,
--- para reabrir o app não repetir o aviso.
function M.track_git_problem(problem: string): ()
    local storage_key = key("desktop_git_problem")
    -- Uma contagem que muda ("3 valores em claro") não é um problema novo.
    local kind = string.gsub(problem, "%f[%w]%d+%f[%W]", "#")
    local alerted = storage.get(storage_key) or ""
    if kind == alerted then
        return
    elseif kind == "" then
        storage.remove(storage_key)
        return
    end
    storage.set(storage_key, kind)
    M.alert(
        "git:" .. date.now(true),
        i18n.tr("Sincronização com Git"),
        problem,
        { view = "settings", target = "gitsync" }
    )
end

--- A situação de um repositório Git (`RepoRefs.notices`).
export type RepoNotice = {
    id: string,
    target: string,
    body: string,
    broken: boolean,
    settled: boolean,
}

--- Repositórios que o próximo deploy não vai conseguir clonar. Avisa uma vez
--- por serviço ou job, e de novo se o problema voltar depois de resolvido.
--- Quem não veio na lista (o daemon acabou de subir) ou ficou sem resposta do
--- provedor continua como estava.
function M.track_repo_problems(notices: { RepoNotice }): ()
    local storage_key = key("desktop_repo_problems")
    local saved = storage.get(storage_key)
    local alerted: { [string]: boolean } = if type(saved) == "table"
        then saved
        else {}
    local changed = false
    for _, notice in ipairs(notices) do
        if notice.broken and not alerted[notice.id] then
            alerted[notice.id] = true
            changed = true
            M.alert(
                "repo:" .. notice.id .. ":" .. date.now(true),
                i18n.tr("Repositório inacessível"),
                notice.body,
                { view = "explorer", target = notice.target }
            )
        elseif not notice.broken and notice.settled and alerted[notice.id] then
            alerted[notice.id] = nil
            changed = true
        end
    end
    if changed then
        storage.set(storage_key, alerted)
    end
end

--- Uma versão nova do Rustploy: um aviso por versão.
function M.track_update(version: string): ()
    local storage_key = key("desktop_update_alerted")
    if storage.get(storage_key) == version then
        return
    end
    storage.set(storage_key, version)
    M.alert(
        "update:" .. version,
        i18n.tr("Nova versão disponível"),
        string.format(
            i18n.tr("O Rustploy %s já pode ser instalado."),
            version
        ),
        { view = "settings", target = "updates" }
    )
end

return M
