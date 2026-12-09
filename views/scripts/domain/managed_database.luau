--!strict
-- domain/managed_database.luau — os databases gerenciados que um projeto usa:
-- monta os comandos de criar e atualizar e fala com a API. Não toca no `ctx` nem
-- abre toast. Limite/timeout vazio = sem limite (a chave some do JSON e o
-- daemon lê None).

local Helpers = require("../support/helpers")

local M = {}

export type Form = {
    env: string,
    limit: string,
    timeout: string,
    overwrite: boolean,
    skip_env: boolean,
}

local function options(form: Form): { [string]: any }
    return {
        env_var = Helpers.trim(form.env),
        overwrite_env = Helpers.is_true(form.overwrite),
        skip_env = Helpers.is_true(form.skip_env),
        connection_limit = tonumber(Helpers.trim(form.limit)),
        statement_timeout_ms = tonumber(Helpers.trim(form.timeout)),
    }
end

-- Devolve o erro (ou nil se deu certo).
local function send(api: any, command: any): string?
    local ok, response = api:rpc_checked(command)
    if ok then
        return nil
    end
    return tostring(response)
end

function M.create(
    api: any,
    server_id: string,
    project_id: string,
    name: string,
    form: Form
): string?
    local command = options(form)
    command.server_service_id = server_id
    command.project_id = project_id
    command.name = Helpers.trim(name)
    return send(api, { ManagedDatabaseCreate = command })
end

function M.update(api: any, id: string, form: Form): string?
    local command = options(form)
    command.id = id
    return send(api, { ManagedDatabaseUpdate = command })
end

function M.delete(api: any, id: string): string?
    return send(api, { ManagedDatabaseDelete = { id = id } })
end

return M
