--!strict
-- Salvar e cancelar o editor .env, por escopo.

local M = {}

local function owner_of(scope: string): any
    if scope == "project" then
        return require("../projects/projects")
    elseif scope == "service" then
        return require("../services/services")
    end
    return require("../../domain/job_env_core")
end

function M.import(scope: string, text: string): ()
    owner_of(scope).import_text(text)
end

function M.cancel(scope: string): ()
    owner_of(scope).cancel_text()
end

return M
