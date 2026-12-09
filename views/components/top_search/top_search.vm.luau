--!strict
local State = require("../../scripts/state")
local Stream = require("../../scripts/handlers/stream")

return {
    state = { query = "" },
    init = function(vm)
        vm.query = State.search_term or ""
    end,
    commands = {
        type_query = function(vm, value: string)
            vm.query = value
            State.search_term = string.lower(value)
            Stream.rebuild_lists()
            Stream.update_open_project()
        end,
    },
}
