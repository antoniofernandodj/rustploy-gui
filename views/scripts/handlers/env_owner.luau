--!strict
-- Quem guarda as variáveis e os secrets de cada escopo (projeto, serviço,
-- job).
local Kinds = require("../types/kinds")
local M = {}

function M.add_env(
    scope: Kinds.EnvScope,
    key: string,
    value: string,
    from_secret: boolean
): boolean
    if scope == "project" then
        return require("projects/projects").add_env(key, value, from_secret)
    elseif scope == "service" then
        return require("services/detail/environment").add_env(
            key,
            value,
            from_secret
        )
    end
    return require("jobs/job_env_core").add_env(key, value, from_secret)
end

function M.add_secret(
    scope: Kinds.EnvScope,
    name: string,
    value: string
): boolean
    if scope == "project" then
        return require("projects/secrets").add_secret(name, value)
    elseif scope == "service" then
        return require("services/detail/environment").add_secret(name, value)
    end
    return require("jobs/job_env_core").add_secret(name, value)
end

function M.import_text(scope: Kinds.EnvScope, text: string): ()
    if scope == "project" then
        require("projects/projects").import_text(text)
    elseif scope == "service" then
        require("services/detail/environment").import_text(text)
    else
        require("jobs/job_env_core").import_text(text)
    end
end

function M.cancel_text(scope: Kinds.EnvScope): ()
    if scope == "project" then
        require("projects/projects").cancel_text()
    elseif scope == "service" then
        require("services/detail/environment").cancel_text()
    else
        require("jobs/job_env_core").cancel_text()
    end
end

return M
