--!strict
-- runtime.vm.luau — as abas da tela Runtime. Entrar na sub-aba Registry busca os tokens (não vêm no snapshot).

return {
    state = {},
    commands = {
        runtime_tab = function(_vm, tab_name: string)
            ctx.runtime_tab = tab_name
            if tab_name == "registry" then
                require("../../scripts/presentation/registry_view").refresh_tokens()
            end
        end,
    },
}
