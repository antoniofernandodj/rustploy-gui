--!strict
-- handlers/shell/explorer_api.luau — o que as partes do Explorador (menus,
-- edição, propriedades) pedem a ele. Elas não podem requerer explorer.luau,
-- que as requer: ele se registra aqui ao carregar.

local Tree = require("../../presentation/explorer_tree")

local M = {}

export type Explorer = {
    publish: () -> (),
    refresh: () -> (),
    current: () -> Tree.Node?,
    target: () -> Tree.Node?,
    chosen: () -> { Tree.Node },
    node: (path: string) -> Tree.Node?,
    find: (kind: string, ref: string) -> Tree.Node?,
    navigate: (path: string, row: string?) -> (),
    enter_row: (path: string) -> (),
    new_tab: (path: string?) -> (),
    open_ref: (kind: string, ref: string, tab_name: string?) -> (),
    move_row: (path: string, direction: number) -> (),
    set_sort: (mode: string) -> (),
    select_row: (path: string) -> (),
    select_all: () -> (),
    invert_selection: () -> (),
}

local registered: Explorer? = nil

function M.register(explorer: Explorer): ()
    registered = explorer
end

function M.get(): Explorer
    return assert(registered, "o Explorador ainda não carregou")
end

return M
