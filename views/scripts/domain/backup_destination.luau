--!strict
-- domain/backup_destination.luau — o destino S3 dos backups de dados: o que se
-- digita vira o `BackupDestination` do protocolo e as chamadas à API. Não toca
-- em store nem abre toast. A chave secreta NUNCA volta do daemon: `secret_set`
-- só diz se existe uma gravada, e a chave em branco significa "manter".

local Protocol = require("../types/protocol")
local Api = require("../infra/net/api")
local Helpers = require("../support/helpers")

local M = {}

export type Form = {
    endpoint: string,
    region: string,
    bucket: string,
    prefix: string,
    path_style: boolean,
    access_key: string,
    secret_key: string,
}

-- O formato do `BackupDestination` do protocolo.
function M.draft(form: Form): Protocol.BackupDestination
    return {
        endpoint = Helpers.trim(form.endpoint),
        region = Helpers.trim(form.region),
        bucket = Helpers.trim(form.bucket),
        prefix = Helpers.trim(form.prefix),
        path_style = Helpers.is_true(form.path_style),
        access_key = Helpers.trim(form.access_key),
        secret_key = if form.secret_key == "" then nil else form.secret_key,
    }
end

-- O destino gravado (sem a chave secreta) ou o erro.
function M.get(api: Api.Client): (Protocol.BackupDestinationView?, string?)
    local ok, response = api:rpc_checked("BackupDestinationGet")
    if ok and response.BackupDestination ~= nil then
        return response.BackupDestination, nil
    end
    return nil, tostring(response)
end

function M.set(
    api: Api.Client,
    form: Form
): (Protocol.BackupDestinationView?, string?)
    local ok, response = api:rpc_checked {
        BackupDestinationSet = { destination = M.draft(form) },
    }
    if ok and response.BackupDestination ~= nil then
        return response.BackupDestination, nil
    end
    return nil, tostring(response)
end

-- Grava, lê e apaga um objeto pequeno no S3, com o que está na tela.
function M.test(api: Api.Client, form: Form): string?
    local ok, response = api:rpc_checked {
        BackupDestinationTest = { destination = M.draft(form) },
    }
    if ok then
        return nil
    end
    return tostring(response)
end

function M.clear(api: Api.Client): string?
    local ok, response = api:rpc_checked("BackupDestinationClear")
    if ok then
        return nil
    end
    return tostring(response)
end

return M
