--!strict
-- list_filter.vm.luau — guarda o termo e refaz as listas da janela com ele.

local State = require("../../scripts/infra/state")
local Stream = require("../../scripts/handlers/shell/stream")

return {
    state = { query = "" },
    init = function(vm: ComponentsListFilterVm)
        vm.query = State.search_term or ""
    end,
    commands = {
        type_query = function(vm: ComponentsListFilterVm, value: string)
            vm.query = value
            State.search_term = string.lower(value)
            Stream.rebuild_lists()
            Stream.update_open_project()
        end,
    },
}
