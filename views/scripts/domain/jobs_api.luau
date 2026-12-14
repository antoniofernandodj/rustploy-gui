--!strict
-- domain/jobs_api.luau — a conversa com a API dos jobs: devolve (resposta,
-- nil) ou (nil, erro), sem store, toast nem diálogo.

local Api = require("../infra/net/api")
local Protocol = require("../types/protocol")
local M = {}

function M.run_now(
    api: Api.Client,
    job_id: string
): (Protocol.ResponseFields?, string?)
    return api:fetch { JobRunNow = { id = job_id } }
end

function M.cancel_run(
    api: Api.Client,
    job_run_id: string
): (Protocol.ResponseFields?, string?)
    return api:fetch { JobRunCancel = { job_run_id = job_run_id } }
end

-- `JobUpdate` substitui o registro inteiro: reenvia o job como está, só com
-- `enabled` trocado.
function M.set_enabled(
    api: Api.Client,
    job: Protocol.Job,
    enabled: boolean
): (Protocol.ResponseFields?, string?)
    return api:fetch {
        JobUpdate = {
            id = job.id,
            name = job.name,
            compose = job.compose,
            git_source = job.git_source,
            main_service = job.main_service,
            env_vars = job.env_vars,
            env_comments = job.env_comments,
            enabled = enabled,
            recurrence = job.recurrence,
        },
    }
end

function M.delete(
    api: Api.Client,
    job_id: string
): (Protocol.ResponseFields?, string?)
    return api:fetch { JobDelete = { id = job_id } }
end

-- Devolve (já_quente, nil) ou (nil, erro): `force` refaz o build sem cache.
function M.warm(
    api: Api.Client,
    job_id: string,
    force: boolean?
): (boolean?, string?)
    local response, problem = api:fetch {
        JobWarm = { job_id = job_id, force = force },
    }
    if not response then
        return nil, problem
    end
    local requested = response.JobWarmRequested
    return requested ~= nil and requested.already_warm == true, nil
end

-- As linhas de log já gravadas de uma execução (vazio se a API recusar).
function M.run_logs(
    api: Api.Client,
    job_run_id: string
): { Protocol.BuildLogLine }
    local response = api:fetch { GetJobLogs = { job_run_id = job_run_id } }
    return json.array(response and response.JobLogs or {})
end

return M
