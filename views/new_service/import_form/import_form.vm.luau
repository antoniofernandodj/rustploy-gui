--!strict
local Import = require("../../scripts/handlers/services/bundle_import")

return {
    state = {
        yaml_text = "",
        service_title = "",
        service_values_text = "",
        project_values_text = "",
        secret_values_text = "",
        drop_domains = false,
        deploy_after = false,
    },
    commands = {
        analyze = function(vm)
            Import.analyze(vm)
        end,
        pick_file = function(vm)
            Import.pick_file(vm)
        end,
        clear = function(vm)
            Import.clear(vm)
        end,
        create = function(vm)
            Import.create(vm)
        end,
        choose = function(vm, key: string)
            Import.choose(vm, key)
        end,
        use_provider = function(vm, provider_id: string)
            Import.use_provider(vm, provider_id)
        end,
    },
}
