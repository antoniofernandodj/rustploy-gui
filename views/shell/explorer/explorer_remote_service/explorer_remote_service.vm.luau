--!strict
-- explorer_remote_service.vm.luau — os botões do serviço remoto; a lógica
-- está em handlers/network/network.luau.

local Stores = require("../../../scripts/infra/screen_stores")

local function network()
    return require("../../../scripts/handlers/network/network")
end

local function remote_service()
    return require("../../../scripts/handlers/network/remote_service")
end

return {
    store = Stores.network,
    state = {},
    commands = {
        deploy_there = function(_vm: ShellExplorerExplorerRemoteServiceVm)
            network().deploy_there()
        end,
        export_here = function(_vm: ShellExplorerExplorerRemoteServiceVm)
            network().export_here()
        end,
        connect_local = function(_vm: ShellExplorerExplorerRemoteServiceVm)
            network().connect_local()
        end,
        pick_project = function(
            _vm: ShellExplorerExplorerRemoteServiceVm,
            project_id: string
        )
            remote_service().pick_local_project(project_id)
        end,
        pick_service = function(
            _vm: ShellExplorerExplorerRemoteServiceVm,
            service_id: string
        )
            Stores.network.set { network_local_service_id = service_id }
        end,
    },
}
