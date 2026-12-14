--!strict
-- runtime.vm.luau — as abas da tela Runtime. Entrar na sub-aba Registry busca
-- os tokens (não vêm no snapshot).

local Stores = require("../../scripts/infra/screen_stores")
return {
    store = Stores.of(
        Stores.containers_shared_2,
        Stores.images_shared,
        Stores.networks_shared,
        Stores.runtime_shared
    ),
    state = {},
    commands = {
        runtime_tab = function(_vm: HomeRuntimeVm, tab_name: string)
            Stores.runtime_shared.set("runtime_tab", tab_name)
            if tab_name == "registry" then
                local RegistryView =
                    require("../../scripts/presentation/registry_view")
                RegistryView.refresh_tokens()
            end
        end,
    },
}
