--!strict
local JobConfig = require("../../scripts/handlers/jobs/job_config")
local format = require("../../scripts/presentation/format")

return {
    state = {
        new_name = "",
        summary = "",
        source_kind = "compose",
        compose = "",
        main_service = "",
        git_providers = json.array({}),
        git_provider_id = "",
        git_repos = json.array({}),
        git_repo = "",
        git_branches = json.array({}),
        git_branch = "",
        compose_path = "docker-compose.yml",
        git_message = "",
        git_busy = false,
        schedule_kind = "manual",
        hours = "6",
        time = "03:00",
        weekday = "0",
        failure = "",
        status_text = "",
        busy_save = false,
    },
    reset_on = { "session" },
    init = function(vm)
        ctx.weekdays = format.weekdays()
        if vm.props.mode == "edit" then
            local State = require("../../scripts/infra/state")
            JobConfig.load(vm, State.jobs_by_id[vm.props.job_id])
        end
    end,
    commands = {
        pick_source = function(vm, kind: string)
            JobConfig.source_picked(vm, kind)
        end,
        pick_provider = function(vm, provider_id: string)
            JobConfig.provider_picked(vm, provider_id)
        end,
        pick_repo = function(vm, full_name: string)
            JobConfig.repo_picked(vm, full_name)
        end,
        pick_kind = function(vm, kind: string)
            vm.schedule_kind = kind
        end,
        delete_env = function(_vm, index: string)
            require("../../scripts/domain/job_draft_env").delete(tonumber(index) or 0)
        end,
        create = function(vm)
            require("../../scripts/handlers/jobs/new_job").create(vm)
        end,
        save = function(vm)
            local config = JobConfig.collect(vm)
            if config then
                require("../../scripts/handlers/jobs/job_screen").save(config)
            end
        end,
    },
}
