--!strict
-- domain/runtime_cleanup.luau — a configuração da limpeza automática do
-- Docker: da `RuntimeCleanupConfig` do daemon para os campos do formulário
-- (texto) e dos campos de volta para ela. Puro: não toca em store nem na API.

local Protocol = require("../types/protocol")
local Helpers = require("../support/helpers")
local HourMinute = require("../support/hour_minute")

local M = {}

export type Form = {
    enabled: boolean,
    kind: string,
    hours: string,
    time: string,
    weekday: string,
    containers: boolean,
    images: boolean,
    images_all: boolean,
    images_older_than_hours: string,
    volumes: boolean,
    volumes_all: boolean,
    networks: boolean,
    build_cache: boolean,
    build_cache_older_than_hours: string,
    warm_after: boolean,
}

-- Recorrência (Option<Recurrence>, externally-tagged) → (kind, hours, hour,
-- minute, weekday). A config sempre tem uma, mesmo com o interruptor geral
-- desligado.
local function unpack_recurrence(
    recurrence: Protocol.Recurrence?
): (string, string, string, string, string)
    if recurrence ~= nil and recurrence.IntervalHours ~= nil then
        return "interval", tostring(recurrence.IntervalHours), "3", "0", "0"
    end
    if recurrence ~= nil and recurrence.Weekly ~= nil then
        return "weekly",
            "6",
            tostring(recurrence.Weekly.hour),
            tostring(recurrence.Weekly.minute),
            tostring(recurrence.Weekly.weekday)
    end
    if recurrence ~= nil and recurrence.Daily ~= nil then
        return "daily",
            "6",
            tostring(recurrence.Daily.hour),
            tostring(recurrence.Daily.minute),
            "0"
    end
    return "daily", "6", "3", "0", "0"
end

function M.form(config: Protocol.RuntimeCleanupConfig): Form
    local kind, hours, hour, minute, weekday =
        unpack_recurrence(config.recurrence)
    return {
        enabled = config.enabled == true,
        kind = kind,
        hours = hours,
        -- Uma chave só, "HH:MM", porque quem edita é o <timeedit>; o daemon
        -- quer hora e minuto separados (a junção e a separação ficam aqui).
        time = HourMinute.hour_minute_join(hour, minute),
        weekday = weekday,
        containers = config.containers == true,
        images = config.images == true,
        images_all = config.images_all == true,
        images_older_than_hours = tostring(
            config.images_older_than_hours or 168
        ),
        volumes = config.volumes == true,
        volumes_all = config.volumes_all == true,
        networks = config.networks == true,
        build_cache = config.build_cache == true,
        build_cache_older_than_hours = tostring(
            config.build_cache_older_than_hours or 168
        ),
        warm_after = config.warm_after_cleanup ~= false,
    }
end

local function recurrence(form: Form): Protocol.Recurrence
    if form.kind == "interval" then
        return { IntervalHours = math.max(1, tonumber(form.hours) or 1) }
    end
    local hour, minute = HourMinute.hour_minute_split(form.time)
    if form.kind == "weekly" then
        return {
            Weekly = {
                weekday = tonumber(form.weekday) or 0,
                hour = hour,
                minute = minute,
            },
        }
    end
    return { Daily = { hour = hour, minute = minute } }
end

-- Horas de retenção do formulário → inteiro >= 0; vazio ou inválido volta ao
-- padrão (168 = uma semana).
local function retention_hours(value: string): number
    local hours = tonumber(value)
    if hours == nil then
        return 168
    end
    return math.max(0, math.floor(hours))
end

-- A `RuntimeCleanupConfig` do protocolo. `last_run_at` volta como veio: um
-- agendamento por intervalo não reinicia a contagem a cada "Salvar".
function M.config(
    form: Form,
    last_run_at: string?
): Protocol.RuntimeCleanupConfig
    return {
        enabled = Helpers.is_true(form.enabled),
        recurrence = recurrence(form),
        containers = Helpers.is_true(form.containers),
        images = Helpers.is_true(form.images),
        images_all = Helpers.is_true(form.images_all),
        volumes = Helpers.is_true(form.volumes),
        volumes_all = Helpers.is_true(form.volumes_all),
        networks = Helpers.is_true(form.networks),
        build_cache = Helpers.is_true(form.build_cache),
        build_cache_older_than_hours = retention_hours(
            form.build_cache_older_than_hours
        ),
        images_older_than_hours = retention_hours(
            form.images_older_than_hours
        ),
        warm_after_cleanup = not Helpers.is_false(form.warm_after),
        last_run_at = last_run_at,
    }
end

-- Algum recurso marcado para limpar (o "Executar agora" exige).
function M.any_selected(form: Form): boolean
    return Helpers.is_true(form.containers)
        or Helpers.is_true(form.images)
        or Helpers.is_true(form.volumes)
        or Helpers.is_true(form.networks)
        or Helpers.is_true(form.build_cache)
end

return M
