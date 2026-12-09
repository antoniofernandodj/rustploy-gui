--!strict
-- deployments.vm.luau — os botões da tela; a lógica está nos handlers.

local function stream(): any
    return require("../../scripts/handlers/shell/stream")
end

return {
    state = {},
    commands = {
        deployments_clear_finished = function(_vm)
            stream().deployments_clear_finished()
        end,
    },
}
