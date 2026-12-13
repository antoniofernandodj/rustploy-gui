--!strict
-- domain/jobs_api.luau — a conversa com a API dos jobs: devolve (ok,
-- resposta), sem store, toast nem diálogo.

local M = {}

function M.run_now(api: any, job_id: string): (boolean, any)
    return api:rpc_checked { JobRunNow = { id = job_id } }
end

function M.cancel_run(api: any, job_run_id: string): (boolean, any)
    return api:rpc_checked { JobRunCancel = { job_run_id = job_run_id } }
end

-- `JobUpdate` substitui o registro inteiro: reenvia o job como está, só com
-- `enabled` trocado.
function M.set_enabled(api: any, job: any, enabled: boolean): (boolean, any)
    return api:rpc_checked {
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

function M.delete(api: any, job_id: string): (boolean, any)
    return api:rpc_checked { JobDelete = { id = job_id } }
end

-- Devolve (ok, já_quente_ou_erro): `force` refaz o build sem cache.
function M.warm(api: any, job_id: string, force: boolean?): (boolean, any)
    local ok, response = api:rpc_checked {
        JobWarm = { job_id = job_id, force = force },
    }
    if not ok then
        return false, response
    end
    local requested = response.JobWarmRequested
    return true, requested ~= nil and requested.already_warm == true
end

-- As linhas de log já gravadas de uma execução (vazio se a API recusar).
function M.run_logs(api: any, job_run_id: string): any
    local ok, response = api:rpc { GetJobLogs = { job_run_id = job_run_id } }
    if ok and response.JobLogs then
        return json.array(response.JobLogs)
    end
    return json.array({})
end

return M
