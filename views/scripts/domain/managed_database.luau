--!strict
-- domain/managed_database.luau — os databases gerenciados que um projeto usa:
-- monta os comandos de criar e atualizar e fala com a API. Não toca em store
-- nem abre toast. Limite/timeout vazio = sem limite (a chave some do JSON e o
-- daemon lê None).

local Protocol = require("../types/protocol")
local Api = require("../infra/net/api")
local Helpers = require("../support/helpers")

local M = {}

export type Form = {
    env: string,
    limit: string,
    timeout: string,
    overwrite: boolean,
    skip_env: boolean,
}

-- Os campos comuns a criar e atualizar.
type Options = {
    env_var: string,
    overwrite_env: boolean,
    skip_env: boolean,
    connection_limit: number?,
    statement_timeout_ms: number?,
}

local function options(form: Form): Options
    return {
        env_var = Helpers.trim(form.env),
        overwrite_env = Helpers.is_true(form.overwrite),
        skip_env = Helpers.is_true(form.skip_env),
        connection_limit = tonumber(Helpers.trim(form.limit)),
        statement_timeout_ms = tonumber(Helpers.trim(form.timeout)),
    }
end

-- Devolve o erro (ou nil se deu certo).
local function send(api: Api.Client, command: Protocol.Command): string?
    local ok, response = api:rpc_checked(command)
    if ok then
        return nil
    end
    return tostring(response)
end

function M.create(
    api: Api.Client,
    server_id: string,
    project_id: string,
    name: string,
    form: Form
): string?
    local shared = options(form)
    local command: Protocol.ManagedDatabaseCreateReq = {
        server_service_id = server_id,
        project_id = project_id,
        name = Helpers.trim(name),
        env_var = shared.env_var,
        overwrite_env = shared.overwrite_env,
        skip_env = shared.skip_env,
        connection_limit = shared.connection_limit,
        statement_timeout_ms = shared.statement_timeout_ms,
    }
    return send(api, { ManagedDatabaseCreate = command })
end

function M.update(api: Api.Client, id: string, form: Form): string?
    local shared = options(form)
    local command: Protocol.ManagedDatabaseUpdateReq = {
        id = id,
        env_var = shared.env_var,
        overwrite_env = shared.overwrite_env,
        skip_env = shared.skip_env,
        connection_limit = shared.connection_limit,
        statement_timeout_ms = shared.statement_timeout_ms,
    }
    return send(api, { ManagedDatabaseUpdate = command })
end

function M.delete(api: Api.Client, id: string): string?
    return send(api, { ManagedDatabaseDelete = { id = id } })
end

return M
