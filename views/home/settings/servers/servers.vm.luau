--!strict
-- servers.vm.luau — o formulário de cadastro e os botões de cada servidor;
-- a lógica está em handlers/network/network.luau.

local Stores = require("../../../scripts/infra/screen_stores")

local function network()
    return require("../../../scripts/handlers/network/network")
end

return {
    store = Stores.remote_servers,
    state = {
        remote_access_key = "",
        server_name = "",
        renaming = "",
        rename_to = "",
    },
    init = function(_vm: HomeSettingsServersVm)
        network().settings_refresh()
    end,
    commands = {
        save = function(vm: HomeSettingsServersVm)
            if
                network().settings_save(vm.remote_access_key, vm.server_name)
            then
                vm.remote_access_key = ""
                vm.server_name = ""
            end
        end,
        test = function(_vm: HomeSettingsServersVm, id: string)
            network().settings_test(id)
        end,
        rename_start = function(
            vm: HomeSettingsServersVm,
            id: string,
            name: string
        )
            vm.renaming = id
            vm.rename_to = name
        end,
        rename_cancel = function(vm: HomeSettingsServersVm)
            vm.renaming = ""
        end,
        rename_save = function(vm: HomeSettingsServersVm)
            if network().settings_rename(vm.renaming, vm.rename_to) then
                vm.renaming = ""
            end
        end,
        remove = function(_vm: HomeSettingsServersVm, id: string)
            network().settings_delete(id)
        end,
    },
}
