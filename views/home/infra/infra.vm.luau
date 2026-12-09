--!strict
-- infra.vm.luau — os botões de Infra; a lógica está nos handlers.

local function infra(): any
    return require("../../scripts/handlers/platform/infra")
end

local function wizard(): any
    return require("../../scripts/handlers/services/wizard")
end

return {
    state = {},
    commands = {
        open_infra_wizard_window = function(_vm)
            wizard().open_infra_wizard_window()
        end,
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
