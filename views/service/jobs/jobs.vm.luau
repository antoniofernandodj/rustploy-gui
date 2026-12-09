--!strict
-- jobs.vm.luau — a aba Jobs do serviço: "Novo job" já com o serviço e abrir um job.

local function links(): any
    return require("../../scripts/handlers/services/detail/links")
end

return {
    state = {},
    commands = {
        pre_deploy_check_delete = function(_vm, arg: any)
            links().pre_deploy_check_delete(arg)
        end,
        pre_deploy_check_reorder = function(_vm)
            links().pre_deploy_check_reorder()
        end,
        new_job = function(_vm)
            require("../../scripts/handlers/jobs/jobs").open_new_job_for_service()
        end,
        open_job = function(_vm, job_id: string)
            require("../../scripts/handlers/jobs/job_screen").open(job_id)
        end,
    },
}
