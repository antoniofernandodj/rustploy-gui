--!strict
-- Notificações visíveis no desktop, persistidas localmente por servidor.
local Stores = require("../infra/screen_stores")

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

--- Publica só as **não lidas**: ao abrir a interface, o que já foi lido não
--- volta. As lidas continuam gravadas (o `add` usa o id delas para não
--- avisar de novo do mesmo evento), mas não aparecem.
function M.refresh(): ()
    local unread: { Notification } = {}
    for _, item in ipairs(records()) do
        if item.read ~= true then
            table.insert(unread, item)
        end
    end
    Stores.desktop.set {
        desktop_notifications = json.array(unread),
        desktop_unread_count = #unread,
        desktop_notification_total = #unread,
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

--- `add`, e também um aviso do sistema operacional quando ela é nova.
function M.alert(
    id: string,
    title: string,
    body: string,
    destination: Destination?
): ()
    if M.add(id, title, body, destination) then
        notify {
            title = title,
            body = body,
            app_name = "Rustploy",
            icon = "rustploy-gui",
        }
    end
end

--- Marca como lida e devolve o destino, se ela tiver um.
function M.mark_read(id: string): Destination?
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
