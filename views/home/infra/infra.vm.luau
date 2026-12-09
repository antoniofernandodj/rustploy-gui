--!strict
-- infra.vm.luau — os botões de Infra; a lógica está nos handlers.

local function infra(): any
    return require("../../scripts/handlers/platform/infra")
end

return {
    state = {},
    commands = {
        infra_refresh = function(_vm)
            infra().refresh()
        end,
        infra_plan_cancel = function(_vm)
            infra().plan_cancel()
        end,
        infra_adopt = function(_vm)
            infra().adopt()
        end,
    },
}
