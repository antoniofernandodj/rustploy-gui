--!strict
-- advanced.vm.luau — os botões da tela; a lógica está nos handlers.

local SnapshotTypes = require("../../scripts/types/snapshot")
local Protocol = require("../../scripts/types/protocol")
local Stores = require("../../scripts/infra/screen_stores")
local H = {}

local Mod = require("../../scripts/handlers/services/services")

function H.consumer_delete(consumer_id: string): ()
    local self_id = Stores.selection_service.selected_service
    if
        not confirm {
            title = i18n.tr("Desfazer o vínculo?"),
            message = i18n.tr(
                "O outro serviço deixa de esperar este subir e, no próximo "
                    .. "deploy, deixa de receber as variáveis de conexão "
                    .. "dele. As variáveis que foram digitadas lá continuam."
            ),
            confirm_label = i18n.tr("Desfazer vínculo"),
            destructive = true,
        }
    then
        return
    end
    Mod.with_other_spec(consumer_id, function(spec: Protocol.ServiceSpec): ()
        local kept = json.array {}
        for _, link in ipairs(spec.links or {}) do
            if link.service_id ~= self_id then
                table.insert(kept, link)
            end
        end
        spec.links = kept
    end)
end

function H.dependency_delete(dependency_id: string): ()
    if
        not confirm {
            title = i18n.tr("Remover dependência?"),
            message = i18n.tr(
                "Este serviço deixa de esperar essa dependência subir antes "
                    .. "dele."
            ),
            confirm_label = i18n.tr("Remover"),
            destructive = true,
        }
    then
        return
    end
    Mod.with_spec(function(spec: Protocol.ServiceSpec): ()
        local kept = json.array {}
        for _, existing_id in ipairs(spec.depends_on or {}) do
            if existing_id ~= dependency_id then
                table.insert(kept, existing_id)
            end
        end
        spec.depends_on = kept
    end)
end

local State = require("../../scripts/infra/state")
local format = require("../../scripts/presentation/format")
local ServiceRuntime = require("../../scripts/domain/service_runtime")

local function spec_of(vm: ServiceAdvancedVm): Protocol.ServiceSpec
    return require("../../scripts/domain/service_spec").from_prop(
        vm.props.spec
    )
end

-- Os outros serviços do projeto, do snapshot (os candidatos a dependência).
local function project_services(
    vm: ServiceAdvancedVm
): { SnapshotTypes.SnapshotServiceRecord }
    local project_id = spec_of(vm).project_id
    local services: { SnapshotTypes.SnapshotServiceRecord } = {}
    for _, pair in ipairs(State.last_pairs) do
        if
            pair.svc
            and pair.svc.spec
            and pair.svc.spec.project_id == project_id
        then
            table.insert(services, pair.svc)
        end
    end
    return services
end

return {
    store = Stores.of(
        Stores.advanced,
        Stores.advanced_shared,
        Stores.advanced_shared_2,
        Stores.selection_service
    ),
    state = {},
    computed = {
        runtime_form = function(vm: ServiceAdvancedVm)
            return json.encode(ServiceRuntime.form(spec_of(vm)))
        end,
        run_args = function(vm: ServiceAdvancedVm)
            local run_args = spec_of(vm).run_args
            return if run_args and #run_args > 0
                then table.concat(run_args, " ")
                else "—"
        end,
        dependencies = function(vm: ServiceAdvancedVm)
            return format.dependency_rows(spec_of(vm), project_services(vm))
        end,
        dependencies_count = function(vm: ServiceAdvancedVm)
            return #(spec_of(vm).depends_on or {})
        end,
        dependency_options = function(vm: ServiceAdvancedVm)
            return format.dependency_options(
                spec_of(vm),
                tostring(vm.props.service_id or ""),
                project_services(vm)
            )
        end,
        consumers = function(vm: ServiceAdvancedVm)
            local spec = spec_of(vm)
            return format.consumer_rows(
                tostring(vm.props.service_id or ""),
                tostring(spec.project_id or ""),
                State.last_pairs
            )
        end,
        consumers_count = function(vm: ServiceAdvancedVm)
            return #(json.decode(vm.consumers) or {})
        end,
        consumer_options = function(vm: ServiceAdvancedVm)
            return format.consumer_options(
                spec_of(vm),
                tostring(vm.props.service_id or ""),
                State.last_pairs
            )
        end,
        is_shared_server = function(vm: ServiceAdvancedVm)
            return spec_of(vm).shared ~= nil
        end,
        accept_links = function(vm: ServiceAdvancedVm)
            local shared = spec_of(vm).shared
            return shared ~= nil and shared.accept_links ~= false
        end,
    },
    commands = {
        consumer_delete = function(_vm: ServiceAdvancedVm, arg: string)
            H.consumer_delete(arg)
        end,
        dependency_delete = function(_vm: ServiceAdvancedVm, arg: string)
            H.dependency_delete(arg)
        end,
    },
}
