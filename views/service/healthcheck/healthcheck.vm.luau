--!strict
-- healthcheck.vm.luau — aba Healthcheck: os campos em edição. O ponto de
-- partida é o healthcheck gravado (prop `saved`, já em texto pelo
-- domain/healthcheck); trocar de serviço ou mudar o gravado volta o formulário
-- a ele.

local Protocol = require("../../scripts/types/protocol")
local Rows = require("../../scripts/types/rows")
local Stores = require("../../scripts/infra/screen_stores")
local Healthcheck = require("../../scripts/domain/healthcheck")

local function services()
    return require("../../scripts/handlers/services/services")
end

-- `type = object`: chega o `Healthcheck.form(…)` que a tela do serviço grava,
-- ou "" antes de o store ter o valor.
local function saved(vm: ServiceHealthcheckVm): Healthcheck.Form?
    local value: unknown = vm.props.saved
    return if type(value) == "table" then value :: Healthcheck.Form else nil
end

return {
    store = Stores.advanced_shared_2,
    state = {
        kinds = json.array({}) :: { Rows.Option },
        kind = "tcp",
        path = "",
        status = "",
        interval = "",
        timeout = "",
        retries = "",
        start = "",
    },
    reset_on = { "service_id", "saved" },

    init = function(vm: ServiceHealthcheckVm)
        vm.kinds = json.array({
            { id = "none", label = "None" },
            { id = "tcp", label = "Tcp" },
            { id = "http", label = "Http" },
            { id = "docker", label = "Docker" },
        })
        local form = saved(vm)
        if form then
            vm.kind = form.kind
            vm.path = form.path
            vm.status = form.status
            vm.interval = form.interval
            vm.timeout = form.timeout
            vm.retries = form.retries
            vm.start = form.start
        end
    end,

    commands = {
        save = function(vm: ServiceHealthcheckVm)
            local form: Healthcheck.Form = {
                kind = vm.kind,
                path = vm.path,
                status = vm.status,
                interval = vm.interval,
                timeout = vm.timeout,
                retries = vm.retries,
                start = vm.start,
            }
            services().save_spec(function(spec: Protocol.ServiceSpec)
                Healthcheck.apply(spec, form)
            end)
        end,
    },
}
