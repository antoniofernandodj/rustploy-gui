--!strict
-- job_card.vm.luau — os botões do cartão de job; sem estado, o `job_id` vem de
-- cada clique.

local function jobs()
    return require("../../scripts/handlers/jobs/jobs")
end

return {
    state = {},
    commands = {
        open_job = function(_vm: ComponentsJobCardVm, job_id: string)
            require("../../scripts/handlers/jobs/job_screen").open(job_id)
        end,
        run_now = function(_vm: ComponentsJobCardVm, job_id: string)
            jobs().run_now(job_id)
        end,
        cancel_run = function(_vm: ComponentsJobCardVm, job_run_id: string)
            jobs().run_cancel(job_run_id)
        end,
        toggle = function(_vm: ComponentsJobCardVm, job_id: string)
            jobs().toggle(job_id)
        end,
        warm = function(_vm: ComponentsJobCardVm, job_id: string)
            jobs().warm(job_id)
        end,
        rebuild = function(_vm: ComponentsJobCardVm, job_id: string)
            jobs().rebuild(job_id)
        end,
        open_logs = function(_vm: ComponentsJobCardVm, job_run_id: string)
            jobs().open_logs_window(job_run_id)
        end,
        delete = function(_vm: ComponentsJobCardVm, job_id: string)
            jobs().delete(job_id)
        end,
    },
}
