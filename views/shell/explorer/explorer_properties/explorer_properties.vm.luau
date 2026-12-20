--!strict
-- explorer_properties.vm.luau — as abas e o fechar do diálogo; a lógica está
-- em handlers/shell/explorer_properties.luau.

local Stores = require("../../../scripts/infra/screen_stores")
local of = require("../../../scripts/infra/screen_stores").of

local function properties()
    return require("../../../scripts/handlers/shell/explorer_properties")
end

return {
    store = of(
        Stores.explorer,
        Stores.selection_project,
        Stores.project_services,
        Stores.job_env_panel_shared
    ),
    state = {},
    commands = {
        tab = function(_vm: ShellExplorerExplorerPropertiesVm, name: string)
            properties().tab(name)
        end,
        enter = function(_vm: ShellExplorerExplorerPropertiesVm)
            properties().enter()
        end,
        close = function(_vm: ShellExplorerExplorerPropertiesVm)
            properties().close()
        end,
    },
}
