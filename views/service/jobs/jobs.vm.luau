--!strict
-- jobs.vm.luau — a aba Jobs do serviço: "Novo job" já com o serviço e abrir um job.

return {
    state = {},
    commands = {
        new_job = function(_vm)
            require("../../scripts/handlers/jobs/jobs").open_new_job_for_service()
        end,
        open_job = function(_vm, job_id: string)
            require("../../scripts/handlers/jobs/job_screen").open(job_id)
        end,
    },
}
