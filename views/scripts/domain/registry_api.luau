--!strict
-- domain/registry_api.luau — a conversa com a API do registry embutido:
-- devolve (resposta, nil) ou (nil, erro), sem store, toast nem diálogo. A
-- resposta é a `Protocol.ResponseFields` do `api:fetch`.

local Api = require("../infra/net/api")
local Protocol = require("../types/protocol")
local M = {}

function M.tag_list(
    api: Api.Client,
    repo: string,
    signal: AbortController?
): (Protocol.ResponseFields?, string?)
    return api:fetch({ RegistryTagList = { repo = repo } }, signal)
end

function M.tag_delete(
    api: Api.Client,
    repo: string,
    tag: string
): (Protocol.ResponseFields?, string?)
    return api:fetch { RegistryTagDelete = { repo = repo, tag = tag } }
end

function M.repo_delete(
    api: Api.Client,
    repo: string
): (Protocol.ResponseFields?, string?)
    return api:fetch { RegistryRepoDelete = { repo = repo } }
end

function M.gc(api: Api.Client): (Protocol.ResponseFields?, string?)
    return api:fetch("RegistryGc")
end

function M.retention_set(
    api: Api.Client,
    enabled: boolean,
    keep_last: number
): (Protocol.ResponseFields?, string?)
    return api:fetch {
        RegistryRetentionSet = {
            config = { enabled = enabled, keep_last = keep_last },
        },
    }
end

function M.token_list(api: Api.Client): (Protocol.ResponseFields?, string?)
    return api:fetch("RegistryTokenList")
end

function M.token_revoke(
    api: Api.Client,
    name: string
): (Protocol.ResponseFields?, string?)
    return api:fetch { RegistryTokenRevoke = { name = name } }
end

function M.token_create(
    api: Api.Client,
    name: string,
    scope: string
): (Protocol.ResponseFields?, string?)
    return api:fetch {
        RegistryTokenCreate = { name = name, scope = scope },
    }
end

return M
