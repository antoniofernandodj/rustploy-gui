--!strict
-- support/hour_minute.luau — "HH:MM" ↔ hora e minuto, saturando na faixa
-- válida.

local M = {}

-- ── Ponte entre o <timeedit> e o protocolo ──────────────────────────────────
-- O <timeedit> do glacier-ui (0.68) guarda o horário numa chave ÚNICA, em ISO
-- ("HH:MM"). O daemon, do outro lado, sempre falou em dois campos separados
-- (`{hour, minute}`, em Recurrence::Daily/Weekly e em RuntimeCleanupConfig).
-- Estas duas funções são a tradução, e existem para que o contrato HTTP não
-- precise mudar por causa de uma troca de widget.

-- (hour, minute) -> "HH:MM". Aceita número ou string (o unpack das recurrences
-- devolve string) e satura na faixa válida, para que um valor corrompido vindo
-- do servidor não produza uma chave que o widget não consegue parsear.
function M.hour_minute_join(hour: any, minute: any): string
    local hour_value = math.floor(tonumber(hour) or 0)
    local minute_value = math.floor(tonumber(minute) or 0)
    if hour_value < 0 then
        hour_value = 0
    elseif hour_value > 23 then
        hour_value = 23
    end
    if minute_value < 0 then
        minute_value = 0
    elseif minute_value > 59 then
        minute_value = 59
    end
    return string.format("%02d:%02d", hour_value, minute_value)
end

-- "HH:MM" -> hour, minute (números). Uma chave vazia ou malformada vira 0h00,
-- que é o mesmo default que o `tonumber(...) or 0` dos handlers já usava.
function M.hour_minute_split(hour_minute_text: any): (number, number)
    local time_text = tostring(hour_minute_text or "")
    local hour_text, minute_text = string.match(time_text, "^(%d+):(%d+)$")
    if not hour_text then
        return 0, 0
    end
    local hour = math.floor(tonumber(hour_text) or 0)
    local minute = math.floor(tonumber(minute_text) or 0)
    if hour < 0 or hour > 23 then
        hour = 0
    end
    if minute < 0 or minute > 59 then
        minute = 0
    end
    return hour, minute
end

return M
