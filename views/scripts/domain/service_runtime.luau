--!strict
-- domain/service_runtime.luau — o que a aba Avançado edita no serviço:
-- réplicas, comando de execução, autostart e auto-deploy pelo registry. Do
-- spec para os campos do formulário e de volta. Puro: não toca em store nem na
-- API.

local Protocol = require("../types/protocol")
local Helpers = require("../support/helpers")

local M = {}

export type Form = {
    replicas: string,
    run_command: string,
    autostart: boolean,
    registry_auto_deploy: boolean,
}

function M.form(spec: Protocol.ServiceSpec): Form
    return {
        replicas = tostring(spec.replicas),
        run_command = spec.run_command or "",
        autostart = spec.autostart ~= false,
        registry_auto_deploy = spec.registry_auto_deploy == true,
    }
end

function M.apply(spec: Protocol.ServiceSpec, form: Form): ()
    local replicas = tonumber(Helpers.trim(form.replicas)) or 1
    if replicas < 1 then
        replicas = 1
    end
    spec.replicas = math.floor(replicas)
    local run_command = Helpers.trim(form.run_command)
    spec.run_command = if run_command ~= "" then run_command else nil
    spec.autostart = Helpers.is_true(form.autostart)
    spec.registry_auto_deploy = Helpers.is_true(form.registry_auto_deploy)
end

return M
