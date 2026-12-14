--!strict
-- runtime.vm.luau — o formulário de execução da aba Avançado (réplicas,
-- comando, autostart, auto-deploy). O ponto de partida é o que está gravado
-- (prop `saved`, em texto, vinda do domain/service_runtime); trocar de serviço
-- ou mudar o gravado volta o formulário a ele.

local Protocol = require("../../scripts/types/protocol")
local Stores = require("../../scripts/infra/screen_stores")
local ServiceRuntime = require("../../scripts/domain/service_runtime")

local function services()
    return require("../../scripts/handlers/services/services")
end

-- `type = object`: chega o `ServiceRuntime.form(spec)` que a tela do serviço
-- grava, ou "" antes de o store ter o valor.
local function saved(vm: ServiceRuntimeVm): ServiceRuntime.Form?
    local value: unknown = vm.props.saved
    return if type(value) == "table" then value :: ServiceRuntime.Form else nil
end

return {
    store = Stores.selection_service,
    state = {
        replicas = "1",
        run_command = "",
        autostart = true,
        registry_auto_deploy = false,
    },
    reset_on = { "service_id", "saved" },

    init = function(vm: ServiceRuntimeVm)
        local form = saved(vm)
        if form then
            vm.replicas = form.replicas
            vm.run_command = form.run_command
            vm.autostart = form.autostart
            vm.registry_auto_deploy = form.registry_auto_deploy
        end
    end,

    commands = {
        save = function(vm: ServiceRuntimeVm)
            local form: ServiceRuntime.Form = {
                replicas = vm.replicas,
                run_command = vm.run_command,
                autostart = vm.autostart,
                registry_auto_deploy = vm.registry_auto_deploy,
            }
            services().save_spec(function(spec: Protocol.ServiceSpec)
                ServiceRuntime.apply(spec, form)
            end)
        end,
    },
}
