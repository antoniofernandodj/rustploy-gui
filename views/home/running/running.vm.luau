--!strict
-- running.vm.luau — os botões da tela; a lógica está nos handlers.

local Screens = require("../../scripts/infra/screen_stores")
local function projects(): any
    return require("../../scripts/handlers/projects/projects")
end

return {
    store = Screens.running,
    state = {},
    commands = {
        open_project = function(_vm, arg: any)
            projects().open_project(arg)
        end,
    },
}
