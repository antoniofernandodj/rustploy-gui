--!strict
-- handlers/services/service_jobs.luau — o que a aba Jobs do serviço lista além
-- da fila. Módulo à parte porque stream.luau e services.luau o usam.

local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local Helpers = require("../../support/helpers")
local format = require("../../presentation/format")

local M = {}

-- Aba Jobs do serviço aberto: os que o têm como gatilho e não estão na fila de
-- pré-deploy (a fila é a lista de cima, de services.luau).
function M.update(): ()
    local snap = State.snap
    local service_id = Stores.selection_service.selected_service or ""
    local queued: { [string]: boolean } = {}
    -- O campo de store vem como a tabela do padrão até alguém gravá-lo:
    -- decode_list aceita os dois (json.decode de uma tabela aborta o
    -- apply_snapshot inteiro).
    local _, queue = Helpers.decode_list(Stores.jobs.pre_deploy_checks)
    for _, check in ipairs(queue) do
        queued[check.id] = true
    end
    local linked = {}
    for _, job in ipairs((snap and snap.jobs) or {}) do
        if
            job.job.trigger_service_id == service_id and not queued[job.job.id]
        then
            table.insert(linked, job)
        end
    end
    local summaries, count = format.job_summaries(
        linked,
        State.jobs_inflight,
        State.repo_refs_by_id
    )
    Stores.jobs.set("service_jobs_grid", format.job_grid(summaries, false))
    Stores.jobs.set("service_jobs_linked_count", count)
    Stores.service.set(
        "service_jobs_count",
        count + (tonumber(Stores.jobs.pre_deploy_checks_count) or 0)
    )
end

return M
