--!strict
-- shell.vm.luau — os botões da tela; a lógica está nos handlers.

local function projects(): any
    return require("../scripts/handlers/projects/projects")
end

return {
    state = {},
    commands = {
        stop_all = function(_vm)
            projects().stop_all()
        end,
    },
}
