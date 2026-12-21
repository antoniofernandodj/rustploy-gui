--!strict
-- explorer_remote_properties.vm.luau — as abas, as caixas de marcar e os
-- botões do diálogo Propriedades de um projeto ou serviço de outro servidor;
-- a lógica está em handlers/shell/explorer_remote.luau.

local Stores = require("../../../scripts/infra/screen_stores")

local function remote()
    return require("../../../scripts/handlers/shell/explorer_remote")
end

return {
    store = Stores.explorer,
    state = {},
    commands = {
        tab = function(
            _vm: ShellExplorerExplorerRemotePropertiesVm,
            name: string
        )
            remote().tab(name)
        end,
        toggle_variable = function(
            _vm: ShellExplorerExplorerRemotePropertiesVm,
            key: string,
            value: boolean | string
        )
            remote().toggle_variable(key, value)
        end,
        toggle_secret = function(
            _vm: ShellExplorerExplorerRemotePropertiesVm,
            name: string,
            value: boolean | string
        )
            remote().toggle_secret(name, value)
        end,
        choose_all = function(_vm: ShellExplorerExplorerRemotePropertiesVm)
            remote().choose_all(true)
        end,
        choose_none = function(_vm: ShellExplorerExplorerRemotePropertiesVm)
            remote().choose_all(false)
        end,
        import_selected = function(
            _vm: ShellExplorerExplorerRemotePropertiesVm
        )
            remote().import_selected()
        end,
        close = function(_vm: ShellExplorerExplorerRemotePropertiesVm)
            remote().close_properties()
        end,
    },
}
