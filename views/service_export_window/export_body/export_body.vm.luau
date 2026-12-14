--!strict
-- export_body.vm.luau — a janela "Exportar serviço": o usuário marca quais
-- variáveis do PROJETO levar (o rustploy não sabe quais o app lê: o container
-- recebe todas); o pacote é gerado em components/export_actions. `export_plan`
-- (store `service_export_window`) é o JSON do ServiceExportPlan, semeado pelo
-- app no open_window.

local Protocol = require("../../scripts/types/protocol")
local Stores = require("../../scripts/infra/screen_stores")
local ServiceExportWindow = Stores.service_export_window

-- O `ServiceExportPlan` guardado no store (em JSON). Antes de o daemon
-- responder é "{}": as listas faltam e viram vazias abaixo.
type Plan = {
    project_env: { Protocol.PlanVar }?,
    service_env: { Protocol.PlanVar }?,
    project_name: string?,
    service_name: string?,
    blocked: string?,
}

local function decoded(raw: unknown): Plan
    local value: unknown = raw
    if type(raw) == "string" then
        local ok, parsed = pcall(json.decode, raw)
        value = if ok then parsed else nil
    end
    return if type(value) == "table" then value :: Plan else {}
end

local function project_env(
    vm: ServiceExportWindowExportBodyVm
): { Protocol.PlanVar }
    return decoded(ServiceExportWindow.export_plan).project_env or {}
end

local function service_names(vm: ServiceExportWindowExportBodyVm): { string }
    local names = {}
    local service_env: { Protocol.PlanVar } = decoded(
        ServiceExportWindow.export_plan
    ).service_env or {}
    for _, env_var in ipairs(service_env) do
        table.insert(
            names,
            env_var.key .. (env_var.is_secret and " 🔒" or "")
        )
    end
    return names
end

local function pick(
    vm: ServiceExportWindowExportBodyVm,
    rule: (env_var: Protocol.PlanVar) -> boolean
): ()
    local picked: { [string]: boolean } = {}
    for _, env_var in ipairs(project_env(vm)) do
        if rule(env_var) then
            picked[env_var.key] = true
        end
    end
    vm.picked = picked
end

local function suggested(env_var: Protocol.PlanVar): boolean
    return env_var.suggested == true
end

return {
    store = Stores.service_export_window,
    state = { picked = {} },
    init = function(vm: ServiceExportWindowExportBodyVm)
        pick(vm, suggested)
    end,
    computed = {
        export_service = function(vm: ServiceExportWindowExportBodyVm)
            return decoded(ServiceExportWindow.export_plan).service_name or ""
        end,
        export_project = function(vm: ServiceExportWindowExportBodyVm)
            return decoded(ServiceExportWindow.export_plan).project_name or ""
        end,
        export_blocked = function(vm: ServiceExportWindowExportBodyVm)
            return decoded(ServiceExportWindow.export_plan).blocked or ""
        end,
        export_service_vars = function(vm: ServiceExportWindowExportBodyVm)
            local names = service_names(vm)
            return #names > 0 and table.concat(names, ", ")
                or i18n.tr("(este serviço não tem variáveis próprias)")
        end,
        export_service_count = function(vm: ServiceExportWindowExportBodyVm)
            return #service_names(vm)
        end,
        export_has_vars = function(vm: ServiceExportWindowExportBodyVm)
            return #project_env(vm) > 0
        end,
        export_picked_count = function(vm: ServiceExportWindowExportBodyVm)
            local count = 0
            for _, env_var in ipairs(project_env(vm)) do
                if vm.picked[env_var.key] then
                    count += 1
                end
            end
            return count
        end,
        -- ☑/☐ por variável do projeto.
        export_vars = function(vm: ServiceExportWindowExportBodyVm)
            local rows = json.array {}
            for _, env_var in ipairs(project_env(vm)) do
                local tags = {}
                if env_var.is_secret then
                    table.insert(tags, "secret")
                end
                if env_var.suggested then
                    table.insert(tags, i18n.tr("citada pelo serviço"))
                end
                table.insert(rows, {
                    key = env_var.key,
                    mark = vm.picked[env_var.key] and "☑" or "☐",
                    tag = table.concat(tags, " · "),
                })
            end
            return json.encode(rows)
        end,
    },
    commands = {
        export_toggle = function(
            vm: ServiceExportWindowExportBodyVm,
            key: string
        )
            local picked = table.clone(vm.picked)
            picked[key] = if picked[key] then nil else true
            vm.picked = picked
        end,
        export_suggested = function(vm: ServiceExportWindowExportBodyVm)
            pick(vm, suggested)
        end,
        export_all = function(vm: ServiceExportWindowExportBodyVm)
            pick(vm, function(_): boolean
                return true
            end)
        end,
        export_none = function(vm: ServiceExportWindowExportBodyVm)
            pick(vm, function(_): boolean
                return false
            end)
        end,
    },
}
