--!strict
-- domain/runtime_api.luau — a conversa com a API do runtime (containers,
-- imagens, volumes e redes do host): limpeza em lote e remoção individual.
-- Devolve (resposta, nil) ou (nil, erro), sem store, toast nem diálogo.

local Api = require("../infra/net/api")
local Protocol = require("../types/protocol")
local M = {}

function M.prune_containers(
    api: Api.Client
): (Protocol.ResponseFields?, string?)
    return api:fetch("PruneContainers")
end

function M.prune_images(
    api: Api.Client,
    all: boolean
): (Protocol.ResponseFields?, string?)
    return api:fetch { PruneImages = { all = all } }
end

function M.prune_volumes(
    api: Api.Client,
    all: boolean
): (Protocol.ResponseFields?, string?)
    return api:fetch { PruneVolumes = { all = all } }
end

function M.prune_build_cache(
    api: Api.Client
): (Protocol.ResponseFields?, string?)
    return api:fetch("PruneBuildCache")
end

function M.prune_networks(api: Api.Client): (Protocol.ResponseFields?, string?)
    return api:fetch("PruneNetworks")
end

function M.remove_container(
    api: Api.Client,
    id: string
): (Protocol.ResponseFields?, string?)
    return api:fetch { RemoveContainer = { id = id } }
end

-- Para um container ÓRFÃO ("removido no git"): o daemon recusa o que ainda
-- pertence a um serviço do estado.
function M.stop_container(
    api: Api.Client,
    id: string
): (Protocol.ResponseFields?, string?)
    return api:fetch { StopContainer = { id = id } }
end

function M.remove_image(
    api: Api.Client,
    id: string
): (Protocol.ResponseFields?, string?)
    return api:fetch { RemoveImage = { id = id } }
end

function M.remove_volume(
    api: Api.Client,
    name: string
): (Protocol.ResponseFields?, string?)
    return api:fetch { RemoveVolume = { name = name } }
end

function M.remove_network(
    api: Api.Client,
    id: string
): (Protocol.ResponseFields?, string?)
    return api:fetch { RemoveNetwork = { id = id } }
end

return M
