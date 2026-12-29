--!strict
-- maintenance.vm.luau — Settings → Manutenção: o formulário da limpeza
-- automática do Docker. Parte da config gravada (prop `saved`, em JSON,
-- montada por domain/runtime_cleanup.luau) e volta a ela quando o gravado
-- muda. Salvar e "Executar agora" falam com o daemon por
-- handlers/settings/settings.luau, que também guarda a lista "aquecer depois
-- da limpeza" e o último resultado.

local Protocol = require("../../../scripts/types/protocol")
local Rows = require("../../../scripts/types/rows")
local Stores = require("../../../scripts/infra/screen_stores")
local RuntimeCleanup = require("../../../scripts/domain/runtime_cleanup")

-- `type = object`: chega o `RuntimeCleanup.form(config)` gravado, ou "" antes
-- de o store ter o valor.
local function saved(vm: HomeSettingsMaintenanceVm): RuntimeCleanup.Form?
    local value: unknown = vm.props.saved
    return if type(value) == "table" then value :: RuntimeCleanup.Form else nil
end

local function form(vm: HomeSettingsMaintenanceVm): RuntimeCleanup.Form
    return {
        enabled = vm.enabled,
        kind = vm.kind,
        hours = vm.hours,
        time = vm.time,
        weekday = vm.weekday,
        containers = vm.containers,
        images = vm.images,
        images_all = vm.images_all,
        images_older_than_hours = vm.images_older_than_hours,
        volumes = vm.volumes,
        volumes_all = vm.volumes_all,
        networks = vm.networks,
        build_cache = vm.build_cache,
        build_cache_older_than_hours = vm.build_cache_older_than_hours,
        warm_after = vm.warm_after,
    }
end

local Mod = require("../../../scripts/handlers/settings/settings")
local State = require("../../../scripts/infra/state")
local Helpers = require("../../../scripts/support/helpers")
local format = require("../../../scripts/presentation/format")

local H = {}

-- Checkbox de um item na Manutenção: fica pendente até o "Salvar".
function H.warm_target_toggle(id: string, value: boolean | string): ()
    State.warm_targets_pending[id] = Helpers.is_true(value)
    Mod.warm_targets_publish()
end

-- Grava a config (já no formato do protocolo, vinda do ViewModel). As escolhas
-- da lista "aquecer depois da limpeza" têm comando próprio: manda só as que
-- mudaram. Devolve o erro (ou nil se gravou); o toast já foi mostrado.
function H.runtime_cleanup_save(config: Protocol.RuntimeCleanupConfig): string?
    local api = State.api
    if not api then
        return "sem conexão"
    end
    config.last_run_at = State.runtime_cleanup_last_run_at_raw
    local ok, response =
        api:rpc_checked { RuntimeCleanupConfigSet = { config = config } }
    if not ok or not response.RuntimeCleanupConfig then
        toast { message = tostring(response), kind = "error" }
        return tostring(response)
    end
    local saved: { [string]: boolean } = {}
    for _, target in
        ipairs(State.warm_targets and State.warm_targets.targets or {})
    do
        saved[target.id] = target.warm == true
    end
    for id, warm in pairs(State.warm_targets_pending) do
        if saved[id] ~= warm and not Mod.warm_target_choice_set(id, warm) then
            break
        end
    end
    Mod.warm_targets_load()
    Mod.runtime_cleanup_apply_config(response.RuntimeCleanupConfig.config)
    Stores.maintenance.set(
        "runtime_cleanup_last_run_text",
        format.runtime_cleanup_last_run_summary(
            response.RuntimeCleanupConfig.last_run
        )
    )
    toast {
        message = tostring(i18n.tr("Limpeza automática salva")),
        kind = "success",
    }
    return nil
end

-- Botão "Executar agora" (a confirmação é do ViewModel): roda os recursos
-- marcados fora do horário agendado, independente do interruptor geral. Roda
-- em background no daemon — `Stores.maintenance.runtime_cleanup_running`
-- volta a "false" quando `Event::RuntimeCleanupCompleted` chega (stream.luau),
-- não pela resposta deste RPC. Devolve o erro (ou nil).
function H.runtime_cleanup_run_now(): string?
    local api = State.api
    if not api then
        return "sem conexão"
    end
    Stores.maintenance.set { runtime_cleanup_running = true }
    local ok, response = api:rpc_checked("RuntimeCleanupRunNow")
    if not ok then
        Stores.maintenance.set { runtime_cleanup_running = false }
        toast { message = tostring(response), kind = "error" }
        return tostring(response)
    end
    return nil
end

return {
    store = Stores.of(Stores.maintenance, Stores.job_form_shared),
    state = {
        kinds = json.array({}) :: { Rows.Option },
        enabled = false,
        kind = "daily",
        hours = "6",
        time = "03:00",
        weekday = "0",
        containers = false,
        images = false,
        images_all = false,
        images_older_than_hours = "168",
        volumes = false,
        volumes_all = false,
        networks = false,
        build_cache = false,
        build_cache_older_than_hours = "168",
        warm_after = true,
        message = "",
    },
    reset_on = { "saved" },

    init = function(vm: HomeSettingsMaintenanceVm)
        vm.kinds = json.array({
            { id = "interval", label = i18n.tr("A cada N horas") },
            { id = "daily", label = i18n.tr("Todo dia") },
            { id = "weekly", label = i18n.tr("Toda semana") },
        })
        local stored = saved(vm)
        if stored then
            vm.enabled = stored.enabled
            vm.kind = stored.kind
            vm.hours = stored.hours
            vm.time = stored.time
            vm.weekday = stored.weekday
            vm.containers = stored.containers
            vm.images = stored.images
            vm.images_all = stored.images_all
            vm.images_older_than_hours = stored.images_older_than_hours
            vm.volumes = stored.volumes
            vm.volumes_all = stored.volumes_all
            vm.networks = stored.networks
            vm.build_cache = stored.build_cache
            vm.build_cache_older_than_hours =
                stored.build_cache_older_than_hours
            vm.warm_after = stored.warm_after
        end
    end,

    commands = {
        -- O motor passa o id do `.gv` e, depois, o valor do clique.
        warm_target_toggle = function(
            _vm: HomeSettingsMaintenanceVm,
            id: string,
            value: boolean | string
        )
            H.warm_target_toggle(id, value)
        end,
        save = function(vm: HomeSettingsMaintenanceVm)
            vm.message = i18n.tr("salvando…")
            local problem =
                H.runtime_cleanup_save(RuntimeCleanup.config(form(vm), nil))
            vm.message = if problem == nil
                then i18n.tr("configurações salvas")
                else i18n.tr("erro: ") .. problem
        end,

        run_now = function(vm: HomeSettingsMaintenanceVm)
            if not RuntimeCleanup.any_selected(form(vm)) then
                vm.message = i18n.tr("marque pelo menos um recurso")
                return
            end
            if
                not confirm {
                    title = i18n.tr("Executar limpeza agora?"),
                    message = i18n.tr(
                        "Roda a limpeza dos recursos marcados imediatamente, "
                            .. "fora do "
                            .. "horário agendado. Ação irreversível."
                    ),
                    confirm_label = i18n.tr("Executar"),
                    destructive = true,
                }
            then
                return
            end
            vm.message = i18n.tr("executando…")
            local problem = H.runtime_cleanup_run_now()
            if problem ~= nil then
                vm.message = i18n.tr("erro: ") .. problem
            end
        end,
    },
}
