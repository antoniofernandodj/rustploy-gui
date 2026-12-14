--!strict
-- domain/deploy_queue_api.luau — a conversa com a API da fila de deploys:
-- devolve (resposta, nil) ou (nil, erro), sem store, toast nem diálogo.

local Api = require("../infra/net/api")
local Protocol = require("../types/protocol")
local M = {}

-- O daemon remove da fila (ou interrompe, se já começou) e devolve o serviço
-- ao repouso.
function M.cancel(
    api: Api.Client,
    deployment_id: string
): (Protocol.ResponseFields?, string?)
    return api:fetch { DeployAbort = { deployment_id = deployment_id } }
end

function M.promote(
    api: Api.Client,
    deployment_id: string
): (Protocol.ResponseFields?, string?)
    return api:fetch {
        DeployQueuePromote = { deployment_id = deployment_id },
    }
end

-- `order` é a lista de deployment_ids na nova ordem.
function M.reorder(
    api: Api.Client,
    order: { string }
): (Protocol.ResponseFields?, string?)
    return api:fetch { DeployQueueReorder = { order = order } }
end

function M.set_paused(
    api: Api.Client,
    paused: boolean
): (Protocol.ResponseFields?, string?)
    return api:fetch { DeployQueuePause = { paused = paused } }
end

return M
