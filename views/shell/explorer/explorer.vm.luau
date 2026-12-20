--!strict
-- explorer.vm.luau — os cliques e os atalhos do Explorador; a lógica está em
-- handlers/shell/explorer.luau.

local Stores = require("../../scripts/infra/screen_stores")
local Selection = require("../../scripts/presentation/explorer_selection")
local Grid = require("../../scripts/presentation/grid_layout")

local function explorer()
    return require("../../scripts/handlers/shell/explorer")
end

local function edit()
    return require("../../scripts/handlers/shell/explorer_edit")
end

local function grant()
    return require("../../scripts/handlers/shell/explorer_grant")
end

local function actions()
    return require("../../scripts/handlers/shell/explorer_actions")
end

-- Os atalhos de teclado atravessam um campo com o foco (Ctrl+C num texto é
-- copiar o texto): só valem com a pasta na tela e nada em edição.
local function key(action: string): ()
    local store = Stores.explorer
    if action == "cancel" then
        edit().cancel_rename()
        explorer().stop_filter()
        explorer().press("close_dialog")
        return
    end
    if
        store.explorer_content == "folder"
        and store.explorer_renaming == ""
        and store.explorer_properties == ""
        and not store.explorer_new_project
        and not Stores.explorer_grant.grant_is_open
        and not Stores.project_environments.environment_destroy_open
        and not store.explorer_address_editing
    then
        explorer().menu(action, "")
    end
end

return {
    store = Stores.of(
        Stores.explorer,
        Stores.explorer_grant,
        Stores.project_environments,
        Stores.destroy_environment
    ),
    state = {},
    commands = {
        menu = function(_vm: ShellExplorerVm, action: string, path: string)
            explorer().menu(action, path)
        end,
        key = function(_vm: ShellExplorerVm, action: string)
            key(action)
        end,
        start_filter = function(_vm: ShellExplorerVm)
            explorer().start_filter()
        end,
        type_filter = function(_vm: ShellExplorerVm, text: string)
            explorer().type_filter(text)
        end,
        stop_filter = function(_vm: ShellExplorerVm)
            explorer().stop_filter()
        end,
        new_tab = function(_vm: ShellExplorerVm)
            explorer().new_tab()
        end,
        type_name = function(_vm: ShellExplorerVm, text: string)
            edit().type_name(text)
        end,
        type_project_name = function(_vm: ShellExplorerVm, text: string)
            Stores.explorer.set { explorer_new_project_name = text }
        end,
        create_project = function(_vm: ShellExplorerVm)
            actions().create_project()
        end,
        commit_rename = function(_vm: ShellExplorerVm)
            edit().commit_rename()
        end,
        back = function(_vm: ShellExplorerVm)
            explorer().back()
        end,
        forward = function(_vm: ShellExplorerVm)
            explorer().forward()
        end,
        up = function(_vm: ShellExplorerVm)
            -- Pelo Alt+↑ dá para chegar aqui com um diálogo por cima.
            local store = Stores.explorer
            if
                store.explorer_properties == ""
                and not store.explorer_new_project
            then
                explorer().up()
            end
        end,
        edit_address = function(_vm: ShellExplorerVm)
            explorer().edit_address()
        end,
        go_to_address = function(_vm: ShellExplorerVm)
            explorer().go_to_address()
        end,
        new_window = function(_vm: ShellExplorerVm)
            explorer().new_window()
        end,
        toggle_toolbar = function(_vm: ShellExplorerVm)
            explorer().toggle_toolbar()
        end,
        toggle_status = function(_vm: ShellExplorerVm)
            explorer().toggle_status()
        end,
        select = function(_vm: ShellExplorerVm, path: string)
            explorer().select(path)
        end,
        press = function(_vm: ShellExplorerVm, action: string)
            explorer().press(action)
        end,
        select_row = function(_vm: ShellExplorerVm, path: string)
            explorer().select_row(path)
        end,
        select_items = function(
            _vm: ShellExplorerVm,
            gesture: Selection.Gesture
        )
            explorer().select_items(gesture)
        end,
        move_item = function(_vm: ShellExplorerVm, move: Grid.Move)
            explorer().move_item(move)
        end,
        drop_infra = function(
            _vm: ShellExplorerVm,
            target: string,
            source: string
        )
            if target ~= "" then
                grant().drop(target, source)
            end
        end,
        name_click = function(_vm: ShellExplorerVm, path: string)
            explorer().name_click(path)
        end,
        tile = function(_vm: ShellExplorerVm, path: string)
            explorer().tile(path)
        end,
        toggle = function(_vm: ShellExplorerVm, path: string)
            explorer().toggle(path)
        end,
        set_mode = function(_vm: ShellExplorerVm, mode: string)
            explorer().set_mode(mode)
        end,
        type_address = function(_vm: ShellExplorerVm, text: string)
            explorer().type_address(text)
        end,
        switch_tab = function(_vm: ShellExplorerVm, id: string)
            explorer().switch_tab(id)
        end,
        close_tab = function(_vm: ShellExplorerVm, id: string)
            explorer().close_tab(id)
        end,
    },
}
