--!strict
local Export = require("../../scripts/handlers/services/service_export")

return {
    state = { include_values = true, yaml_preview = "" },
    commands = {
        save = function(vm)
            Export.save(vm.include_values)
        end,
        show = function(vm)
            local yaml = Export.generate(vm.include_values)
            if yaml then
                vm.yaml_preview = yaml
            end
        end,
        copy_text = function(vm)
            copy(vm.yaml_preview)
            toast {
                message = i18n.tr("Copiado para a área de transferência"),
                kind = "success",
            }
        end,
    },
}
