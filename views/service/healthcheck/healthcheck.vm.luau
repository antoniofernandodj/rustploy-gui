--!strict
-- healthcheck.vm.luau — aba Healthcheck: os campos em edição. O ponto de
-- partida é o healthcheck gravado (prop `saved`, já em texto pelo
-- domain/healthcheck); trocar de serviço ou mudar o gravado volta o formulário
-- a ele.

local Screens = require("../../scripts/infra/screen_stores")
local Healthcheck = require("../../scripts/domain/healthcheck")

local function services(): any
    return require("../../scripts/handlers/services/services")
end

local FIELDS =
    { "kind", "path", "status", "interval", "timeout", "retries", "start" }

local function saved(vm: any): any
    local value = vm.props.saved
    if type(value) == "string" then
        return if value == "" then {} else json.decode(value)
    end
    return value or {}
end

return {
    store = Screens.advanced_shared_2,
    state = {
        kinds = json.array({}),
        kind = "tcp",
        path = "",
        status = "",
        interval = "",
        timeout = "",
        retries = "",
        start = "",
    },
    reset_on = { "service_id", "saved" },

    init = function(vm)
        vm.kinds = json.array({
            { id = "none", label = "None" },
            { id = "tcp", label = "Tcp" },
            { id = "http", label = "Http" },
            { id = "docker", label = "Docker" },
        })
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
                Healthcheck.apply(spec, form)
            end)
        end,
    },
}
