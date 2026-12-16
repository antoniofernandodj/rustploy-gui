--!strict
-- jobs.vm.luau — a aba Jobs do serviço: "Novo job" já com o serviço e abrir um
-- job.

local Protocol = require("../../scripts/types/protocol")
local Stores = require("../../scripts/infra/screen_stores")
local H = {}

local Mod = require("../../scripts/handlers/services/services")

function H.pre_deploy_check_delete(job_id: string): ()
    if
        not confirm {
            title = i18n.tr("Remover o check da fila?"),
            message = i18n.tr(
                "O job deixa de rodar antes de cada deploy deste serviço. O "
                    .. "job em si não é apagado."
            ),
            confirm_label = i18n.tr("Remover"),
            destructive = true,
        }
    then
        return
    end
    Mod.with_spec(function(spec: Protocol.ServiceSpec): ()
        Mod.materialize_pre_deploy(spec)
        local kept = json.array {}
        for _, queued_job_id in ipairs(spec.pre_deploy_job_ids or {}) do
            if queued_job_id ~= job_id then
                table.insert(kept, queued_job_id)
            end
        end
        spec.pre_deploy_job_ids = kept
    end)
end

-- Reordena a fila (arraste): `v` é um JSON array de job_ids na nova ordem
-- (mesmo formato de `env_reorder` — o `reorder_key` do foreach é `id`).
function H.pre_deploy_check_reorder(reorder_json: string?): ()
    if not reorder_json then
        return
    end
    local json_decode_ok, job_ids = pcall(json.decode, reorder_json)
    if not json_decode_ok or type(job_ids) ~= "table" then
        return
    end
    Mod.with_spec(function(spec: Protocol.ServiceSpec): ()
        Mod.materialize_pre_deploy(spec)
        spec.pre_deploy_job_ids = json.array(job_ids)
    end)
end

return {
    store = Stores.of(Stores.jobs, Stores.selection_service),
    state = {},
    commands = {
        pre_deploy_check_delete = function(_vm: ServiceJobsVm, arg: string)
            H.pre_deploy_check_delete(arg)
        end,
        pre_deploy_check_reorder = function(
            _vm: ServiceJobsVm,
            job_ids_json: string?
        )
            H.pre_deploy_check_reorder(job_ids_json)
        end,
        new_job = function(_vm: ServiceJobsVm)
            local Jobs = require("../../scripts/handlers/jobs/jobs")
            Jobs.open_new_job_for_service()
        end,
        open_job = function(_vm: ServiceJobsVm, job_id: string)
            require("../../scripts/handlers/jobs/job_screen").open(job_id)
        end,
    },
}
