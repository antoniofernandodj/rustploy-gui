--!strict
-- domain/registry_api.luau — a conversa com a API do registry embutido:
-- devolve (ok, resposta), sem store, toast nem diálogo.

local M = {}

function M.tag_list(api: any, repo: string): (boolean, any)
    return api:rpc_checked { RegistryTagList = { repo = repo } }
end

function M.tag_delete(api: any, repo: string, tag: string): (boolean, any)
    return api:rpc_checked { RegistryTagDelete = { repo = repo, tag = tag } }
end

function M.repo_delete(api: any, repo: string): (boolean, any)
    return api:rpc_checked { RegistryRepoDelete = { repo = repo } }
end

function M.gc(api: any): (boolean, any)
    return api:rpc_checked("RegistryGc")
end

function M.retention_set(
    api: any,
    enabled: boolean,
    keep_last: number
): (boolean, any)
    return api:rpc_checked {
        RegistryRetentionSet = {
            config = { enabled = enabled, keep_last = keep_last },
        },
    }
end

function M.token_list(api: any): (boolean, any)
    return api:rpc("RegistryTokenList")
end

function M.token_revoke(api: any, name: string): (boolean, any)
    return api:rpc_checked { RegistryTokenRevoke = { name = name } }
end

function M.token_create(api: any, name: string, scope: string): (boolean, any)
    return api:rpc_checked {
        RegistryTokenCreate = { name = name, scope = scope },
    }
end

return M
