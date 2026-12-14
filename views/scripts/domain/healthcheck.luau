--!strict
-- domain/healthcheck.luau — o healthcheck de um serviço: do spec para os
-- campos do formulário (texto) e dos campos de volta para o spec. Puro: não
-- toca no store nem na API.

local Protocol = require("../types/protocol")
local Helpers = require("../support/helpers")

local M = {}

export type Form = {
    kind: string,
    path: string,
    status: string,
    interval: string,
    timeout: string,
    retries: string,
    start: string,
}

-- Os campos do formulário a partir do `spec.healthcheck`.
function M.form(healthcheck: Protocol.Healthcheck): Form
    local kind, path, status = "tcp", "", ""
    if type(healthcheck.kind) == "table" and healthcheck.kind.Http then
        kind = "http"
        path = healthcheck.kind.Http.path or ""
        status = tostring(healthcheck.kind.Http.expected_status)
    elseif healthcheck.kind == "None" then
        kind = "none"
    elseif healthcheck.kind == "DockerNative" then
        kind = "docker"
    end
    return {
        kind = kind,
        path = path,
        status = status,
        interval = tostring(healthcheck.interval_secs),
        timeout = tostring(healthcheck.timeout_secs),
        retries = tostring(healthcheck.retries),
        start = tostring(healthcheck.start_period_secs),
    }
end

-- Grava os campos no `spec.healthcheck`; um número ilegível mantém o gravado.
function M.apply(spec: Protocol.ServiceSpec, form: Form): ()
    local kind: Protocol.HealthcheckKind
    if form.kind == "none" then
        kind = "None"
    elseif form.kind == "http" then
        local path = Helpers.trim(form.path)
        if path == "" then
            path = "/"
        end
        kind = {
            Http = {
                path = path,
                expected_status = tonumber(Helpers.trim(form.status)) or 200,
            },
        }
    elseif form.kind == "docker" then
        kind = "DockerNative"
    else
        kind = "Tcp"
    end
    local current = spec.healthcheck
    spec.healthcheck = {
        kind = kind,
        interval_secs = tonumber(Helpers.trim(form.interval))
            or current.interval_secs,
        timeout_secs = tonumber(Helpers.trim(form.timeout))
            or current.timeout_secs,
        retries = tonumber(Helpers.trim(form.retries)) or current.retries,
        start_period_secs = tonumber(Helpers.trim(form.start))
            or current.start_period_secs,
    }
end

return M
