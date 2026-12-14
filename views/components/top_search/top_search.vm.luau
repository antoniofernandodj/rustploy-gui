--!strict
local State = require("../../scripts/infra/state")
local Stream = require("../../scripts/handlers/shell/stream")

return {
    state = { query = "" },
    init = function(vm: ComponentsTopSearchVm)
        vm.query = State.search_term or ""
    end,
    commands = {
        type_query = function(vm: ComponentsTopSearchVm, value: string)
            vm.query = value
            State.search_term = string.lower(value)
            Stream.rebuild_lists()
            Stream.update_open_project()
        end,
    },
}
