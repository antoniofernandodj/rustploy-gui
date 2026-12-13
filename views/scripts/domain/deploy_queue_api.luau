--!strict
-- domain/deploy_queue_api.luau — a conversa com a API da fila de deploys:
-- devolve (ok, resposta), sem store, toast nem diálogo.

local M = {}

-- O daemon remove da fila (ou interrompe, se já começou) e devolve o serviço
-- ao repouso.
function M.cancel(api: any, deployment_id: string): (boolean, any)
    return api:rpc_checked { DeployAbort = { deployment_id = deployment_id } }
end

function M.promote(api: any, deployment_id: string): (boolean, any)
    return api:rpc_checked {
        DeployQueuePromote = { deployment_id = deployment_id },
    }
end

-- `order` é a lista de deployment_ids na nova ordem.
function M.reorder(api: any, order: { string }): (boolean, any)
    return api:rpc_checked { DeployQueueReorder = { order = order } }
end

function M.set_paused(api: any, paused: boolean): (boolean, any)
    return api:rpc_checked { DeployQueuePause = { paused = paused } }
end

return M
