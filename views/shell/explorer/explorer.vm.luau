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
        tile = function(_vm: ShellExplorerVm, path: string)
            explorer().tile(path)
        end,
        toggle = function(_vm: ShellExplorerVm, path: string)
            explorer().toggle(path)
        end,
        up = function(_vm: ShellExplorerVm)
            explorer().up()
        end,
        set_mode = function(_vm: ShellExplorerVm, mode: string)
            explorer().set_mode(mode)
        end,
        set_sort = function(_vm: ShellExplorerVm, mode: string)
            explorer().set_sort(mode)
        end,
        move_row = function(
            _vm: ShellExplorerVm,
            path: string,
            direction: number
        )
            explorer().move_row(path, direction)
        end,
        reorder_rows = function(_vm: ShellExplorerVm, order_json: string?)
            explorer().reorder_rows(order_json or "")
        end,
        create_project = function(_vm: ShellExplorerVm)
            explorer().create_project_window()
        end,
        disconnect = function(_vm: ShellExplorerVm)
            require("../../scripts/handlers/shell/connection").disconnect()
        end,
        bar = function(_vm: ShellExplorerVm, action: string)
            explorer().bar(action)
        end,
    },
}
