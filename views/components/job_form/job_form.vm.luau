--!strict
local H = {}

local JobConfig = require("../../scripts/handlers/jobs/job_config")
local format = require("../../scripts/presentation/format")

local Api = require("../../scripts/infra/net/api")
local Helpers = require("../../scripts/support/helpers")
local Draft = require("../../scripts/domain/job_draft_env")

function H.create(form: any): ()
    local url = form.props.api_url or ""
    if url == "" then
        form.failure = i18n.tr("sem conexão — reabra a janela pelo app")
        return
    end
    local name = Helpers.trim(form.new_name)
    if name == "" then
        form.failure = i18n.tr("informe um nome")
        return
    end
    local config = JobConfig.collect(form)
    if not config then
        return
    end

    form.status_text = i18n.tr("criando…")
    form.busy_save = true
    local save_ok, save_response = Api.new(url, form.props.api_token):rpc_checked {
        JobCreate = {
            project_id = form.props.project_id,
            trigger_service_id = form.props.trigger_service_id,
            name = name,
            description = Helpers.trim(form.summary),
            compose = config.compose,
            git_source = config.git_source,
            main_service = config.main_service,
            env_vars = Draft.vars(),
            env_comments = json.array({}),
            recurrence = config.recurrence,
        },
    }
    form.busy_save = false
    if not save_ok then
        form.status_text = ""
        form.failure = "erro: " .. tostring(save_response)
        return
    end

    -- O app abre a tela do job criado (é lá que ficam variáveis e secrets).
    local job = (type(save_response) == "table" and save_response.Job) or {}
    broadcast("job_created", { id = job.id, name = job.name or name })
    close_window()
end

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
            H.create(vm)
        end,
        save = function(vm)
            local config = JobConfig.collect(vm)
            if config then
                require("../../scripts/handlers/jobs/job_screen").save(config)
            end
        end,
    },
}
