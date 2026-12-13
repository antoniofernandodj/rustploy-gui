--!strict
-- domain/runtime_api.luau — a conversa com a API do runtime (containers,
-- imagens, volumes e redes do host): limpeza em lote e remoção individual.
-- Devolve (ok, resposta), sem store, toast nem diálogo.

local M = {}

function M.prune_containers(api: any): (boolean, any)
    return api:rpc_checked("PruneContainers")
end

function M.prune_images(api: any, all: boolean): (boolean, any)
    return api:rpc_checked { PruneImages = { all = all } }
end

function M.prune_volumes(api: any, all: boolean): (boolean, any)
    return api:rpc_checked { PruneVolumes = { all = all } }
end

function M.prune_networks(api: any): (boolean, any)
    return api:rpc_checked("PruneNetworks")
end

function M.remove_container(api: any, id: string): (boolean, any)
    return api:rpc_checked { RemoveContainer = { id = id } }
end

-- Para um container ÓRFÃO ("removido no git"): o daemon recusa o que ainda
-- pertence a um serviço do estado.
function M.stop_container(api: any, id: string): (boolean, any)
    return api:rpc_checked { StopContainer = { id = id } }
end

function M.remove_image(api: any, id: string): (boolean, any)
    return api:rpc_checked { RemoveImage = { id = id } }
end

function M.remove_volume(api: any, name: string): (boolean, any)
    return api:rpc_checked { RemoveVolume = { name = name } }
end

function M.remove_network(api: any, id: string): (boolean, any)
    return api:rpc_checked { RemoveNetwork = { id = id } }
end

return M
