--!strict
-- runtime.vm.luau — o formulário de execução da aba Avançado (réplicas, comando,
-- autostart, auto-deploy). O ponto de partida é o que está gravado (prop
-- `saved`, em texto, vinda do domain/service_runtime); trocar de serviço ou
-- mudar o gravado volta o formulário a ele.

local Screens = require("../../scripts/infra/screen_stores")
local ServiceRuntime = require("../../scripts/domain/service_runtime")

local function services(): any
    return require("../../scripts/handlers/services/services")
end

local FIELDS =
    { "replicas", "run_command", "autostart", "registry_auto_deploy" }

local function saved(vm: any): any
    local value = vm.props.saved
    if type(value) == "string" then
        return if value == "" then {} else json.decode(value)
    end
    return value or {}
end

return {
    store = Screens.selection_service,
    state = {
        replicas = "1",
        run_command = "",
        autostart = true,
        registry_auto_deploy = false,
    },
    reset_on = { "service_id", "saved" },

    init = function(vm)
        for name, value in saved(vm) do
            vm[name] = value
        end
    end,

    commands = {
        save = function(vm)
            local form: any = {}
            for _, name in FIELDS do
                form[name] = vm[name]
            end
            services().save_spec(function(spec: any)
                ServiceRuntime.apply(spec, form)
            end)
        end,
    },
}
