-- Notificações visíveis no desktop, persistidas localmente por servidor.
local Stores = require("../infra/screen_stores")

local M = {}

local function key(): string
    local address = tostring(Stores.api.api_url or "servidor")
    return "desktop_notifications:" .. string.gsub(address, "[^%w%-_.]", "_")
end

local function records(): { any }
    local saved = storage.get(key())
    return if type(saved) == "table" then saved else {}
end

function M.refresh(): ()
    local saved = records()
    local unread = 0
    for _, item in ipairs(saved) do
        if item.read ~= true then
            unread += 1
        end
    end
    Stores.desktop.set {
        desktop_notifications = json.array(saved),
        desktop_unread_count = unread,
        desktop_notification_total = #saved,
    }
end

function M.add(id: string, title: string, body: string): boolean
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
    })
    while #saved > 100 do
        table.remove(saved)
    end
    storage.set(key(), saved)
    M.refresh()
    return true
end

function M.mark_read(id: string): ()
    local saved = records()
    for _, item in ipairs(saved) do
        if item.id == id then
            item.read = true
            break
        end
    end
    storage.set(key(), saved)
    M.refresh()
end

return M
