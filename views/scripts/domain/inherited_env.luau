--!strict
-- inherited_env.luau — o que um serviço ou um job herda além das próprias
-- variáveis, como seções do `.env` (o mesmo que o daemon funde em
-- features/deploy/env_resolve.rs).

local Protocol = require("../types/protocol")
local State = require("../infra/state")

local M = {}

export type Section = {
    title: string,
    env_vars: { Protocol.EnvVar }?,
    env_comments: { Protocol.EnvComment }?,
}

--- As variáveis do projeto `project_id`.
function M.of_project(project_id: string): { Section }
    for _, project in ipairs(State.snap and State.snap.projects or {}) do
        if project.id == project_id then
            return {
                {
                    title = "Project env vars",
                    env_vars = project.env_vars,
                    env_comments = project.env_comments,
                },
            }
        end
    end
    return {}
end

--- O que um job herda: as do serviço que o dispara (se houver) e as do
--- projeto.
function M.of_job(project_id: string, trigger_service_id: string?): { Section }
    local sections = M.of_project(project_id)
    for _, entry in ipairs(State.snap and State.snap.services or {}) do
        local service = entry.service
        if service and service.id == trigger_service_id then
            table.insert(sections, 1, {
                title = "Service env vars",
                env_vars = service.spec.env_vars,
                env_comments = service.spec.env_comments,
            })
        end
    end
    return sections
end

return M
