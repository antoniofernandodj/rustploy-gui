--!strict
-- runtime.vm.luau — as abas da tela Runtime. Entrar na sub-aba Registry busca
-- os tokens (não vêm no snapshot).

local Screens = require("../../scripts/infra/screen_stores")
return {
    store = {
        Screens.containers_shared_2,
        Screens.images_shared,
        Screens.networks_shared,
        Screens.runtime_shared,
    },
    state = {},
    commands = {
        runtime_tab = function(_vm, tab_name: string)
            Screens.runtime_shared.runtime_tab = tab_name
            if tab_name == "registry" then
                local RegistryView =
                    require("../../scripts/presentation/registry_view")
                RegistryView.refresh_tokens()
            end
        end,
    },
}
