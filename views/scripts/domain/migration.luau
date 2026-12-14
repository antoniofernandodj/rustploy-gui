--!strict
-- domain/migration.luau — iniciar a migração de um banco para um servidor
-- compartilhado. Não toca em store nem abre toast.

local Api = require("../infra/net/api")
local Helpers = require("../support/helpers")

local M = {}

function M.complete(database: string, destination: string): boolean
    return destination ~= "" and Helpers.trim(database) ~= ""
end

-- Devolve o erro (ou nil se a migração começou).
function M.start(
    api: Api.Client,
    service_id: string,
    database: string,
    destination: string,
    env_var: string
): string?
    local ok, response = api:rpc_checked {
        MigrationStart = {
            source_service_id = service_id,
            source_database = Helpers.trim(database),
            dest_database_id = destination,
            env_var = Helpers.trim(env_var),
        },
    }
    if ok then
        return nil
    end
    return tostring(response)
end

return M
