--!strict
-- runtime.vm.luau — os botões da tela; a lógica está nos handlers.

local function nav(): any
    return require("../../scripts/handlers/shell/nav")
end

return {
    state = {},
    commands = {
        runtime_tab = function(_vm, arg: any)
            nav().runtime_tab(arg)
        end,
    },
}
