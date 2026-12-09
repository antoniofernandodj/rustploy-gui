--!strict
-- maintenance.vm.luau — Settings → Manutenção: o formulário da limpeza
-- automática do Docker. Parte da config gravada (prop `saved`, em JSON, montada
-- por domain/runtime_cleanup.luau) e volta a ela quando o gravado muda. Salvar e
-- "Executar agora" falam com o daemon por handlers/settings/settings.luau, que também
-- guarda a lista "aquecer depois da limpeza" e o último resultado.

local RuntimeCleanup = require("../../../scripts/domain/runtime_cleanup")

local function settings(): any
    return require("../../../scripts/handlers/settings/settings")
end

local FIELDS = {
    "enabled",
    "kind",
    "hours",
    "time",
    "weekday",
    "containers",
    "images",
    "images_all",
    "images_older_than_hours",
    "volumes",
    "volumes_all",
    "networks",
    "build_cache",
    "build_cache_older_than_hours",
    "warm_after",
}

local function saved(vm: any): any
    local value = vm.props.saved
    if type(value) == "string" then
        return if value == "" then {} else json.decode(value)
    end
    return value or {}
end

local function form(vm: any): any
    local current: any = {}
    for _, name in FIELDS do
        current[name] = vm[name]
    end
    return current
end

local function settings_handlers(): any
    return require("../../../scripts/handlers/settings/settings")
end

return {
    state = {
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

    init = function(vm)
        for name, value in saved(vm) do
            vm[name] = value
        end
    end,

    commands = {
        warm_target_toggle = function(_vm, arg: any)
            settings_handlers().warm_target_toggle(arg)
        end,
        save = function(vm)
            vm.message = i18n.tr("salvando…")
            local problem = settings().runtime_cleanup_save(
                RuntimeCleanup.config(form(vm), nil)
            )
            vm.message = if problem == nil
                then i18n.tr("configurações salvas")
                else i18n.tr("erro: ") .. problem
        end,

        run_now = function(vm)
            if not RuntimeCleanup.any_selected(form(vm)) then
                vm.message = i18n.tr("marque pelo menos um recurso")
                return
            end
            if
                not confirm {
                    title = i18n.tr("Executar limpeza agora?"),
                    message = i18n.tr(
                        "Roda a limpeza dos recursos marcados imediatamente, fora do "
                            .. "horário agendado. Ação irreversível."
                    ),
                    confirm_label = i18n.tr("Executar"),
                    destructive = true,
                }
            then
                return
            end
            vm.message = i18n.tr("executando…")
            local problem = settings().runtime_cleanup_run_now()
            if problem ~= nil then
                vm.message = i18n.tr("erro: ") .. problem
            end
        end,
    },
}
