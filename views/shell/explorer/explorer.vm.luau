--!strict
-- explorer.vm.luau — os cliques do Explorador; a lógica está em
-- handlers/shell/explorer.luau.

local Stores = require("../../scripts/infra/screen_stores")

local function explorer()
    return require("../../scripts/handlers/shell/explorer")
end

return {
    store = Stores.of(Stores.explorer),
    state = {},
    commands = {
        select = function(_vm: ShellExplorerVm, path: string)
            explorer().select(path)
        end,
        select_row = function(_vm: ShellExplorerVm, path: string)
            explorer().select_row(path)
        end,
        enter_row = function(_vm: ShellExplorerVm, path: string)
            explorer().enter_row(path)
        end,
        menu = function(_vm: ShellExplorerVm, action: string, path: string)
            explorer().menu(action, path)
        end,
        open_selected = function(_vm: ShellExplorerVm)
            explorer().open_selected()
        end,
    },
}
