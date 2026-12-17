--!strict
-- running.vm.luau — os botões da tela; a lógica está nos handlers.

local Stores = require("../../scripts/infra/screen_stores")
local function projects()
    return require("../../scripts/handlers/projects/projects")
end

return {
    store = Stores.running,
    state = {},
    commands = {
        open_project = function(_vm: HomeRunningVm, arg: string)
            projects().open_project(arg)
        end,
        stop_all = function(_vm: HomeRunningVm)
            require("../../scripts/handlers/services/stop_all").run()
        end,
    },
}
