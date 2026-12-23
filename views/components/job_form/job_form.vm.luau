--!strict
local Protocol = require("../../scripts/types/protocol")
local Stores = require("../../scripts/infra/screen_stores")
local H = {}

local format = require("../../scripts/presentation/format")

local Api = require("../../scripts/infra/net/api")
local Helpers = require("../../scripts/support/helpers")
local Draft = require("../../scripts/domain/job_draft_env")
local Git = require("../../scripts/presentation/git")

function H.create(form: ComponentsJobFormVm): ()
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
    local config = H.collect(form)
    if not config then
        return
    end

    form.status_text = i18n.tr("criando…")
    form.busy_save = true
    local save_ok, save_response = Api.new(url, form.props.api_token)
        :rpc_checked {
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

local State = require("../../scripts/infra/state")
local Stream = require("../../scripts/handlers/shell/stream")

-- "Salvar" da aba Geral. As variáveis e o liga/desliga vão como estão no
-- daemon agora, para não desfazer o que a aba Variáveis acabou de gravar.
-- O que a aba Geral grava (o resto do `JobUpdate` vem do daemon).
export type JobConfig = {
    compose: string,
    git_source: Protocol.JobGitSource?,
    main_service: string,
    recurrence: Protocol.Recurrence?,
}

function H.save(config: JobConfig): ()
    local api = State.api
    local job_id = Stores.selection_job.selected_job or ""
    local job = State.jobs_by_id[job_id]
    if not api or not job then
        return
    end
    local list_response =
        api:fetch { JobList = { project_id = job.project_id } }
    local current: Protocol.Job = job
    local jobs = list_response and list_response.Jobs
    if jobs then
        for _, item in ipairs(jobs) do
            if item.id == job_id then
                current = item
            end
        end
    end
    local _, problem = api:fetch {
        JobUpdate = {
            id = job_id,
            name = current.name,
            compose = config.compose,
            git_source = config.git_source,
            main_service = config.main_service,
            env_vars = current.env_vars or json.array({}),
            env_comments = current.env_comments or json.array({}),
            enabled = current.enabled ~= false,
            recurrence = config.recurrence,
        },
    }
    if problem == nil then
        toast { message = tostring(i18n.tr("Job salvo")), kind = "success" }
        Stream.refresh_now()
    else
        toast { message = problem, kind = "error" }
    end
end

local Mod = require("../../scripts/handlers/jobs/job_config")
local HourMinute = require("../../scripts/support/hour_minute")

-- Fonte Git gravada no job aberto: a credencial dela continua se o repositório
-- não mudar.
local saved_git: Protocol.JobGitSource? = nil

function H.as_list(value: unknown): { unknown }
    local ok, list = Helpers.decode_list(value)
    return json.array(ok and list or {})
end

-- Recorrência (Option<Recurrence>, externally-tagged) → (kind, hours, hour,
-- minute, weekday), pro formulário. Inverso do bloco em o envio.
function H.unpack_recurrence(
    recurrence: Protocol.Recurrence?
): (string, string, string, string, string)
    if recurrence == nil then
        return "manual", "6", "3", "0", "0"
    end
    if recurrence.IntervalHours ~= nil then
        return "interval", tostring(recurrence.IntervalHours), "3", "0", "0"
    end
    if recurrence.Daily ~= nil then
        return "daily",
            "6",
            tostring(recurrence.Daily.hour),
            tostring(recurrence.Daily.minute),
            "0"
    end
    if recurrence.Weekly ~= nil then
        return "weekly",
            "6",
            tostring(recurrence.Weekly.hour),
            tostring(recurrence.Weekly.minute),
            tostring(recurrence.Weekly.weekday)
    end
    return "manual", "6", "3", "0", "0"
end

-- Preenche o formulário com um job existente. Para um job de Git, busca conta,
-- repositórios e branches (só a partir de uma ação, nunca no `init`).
function H.load(form: ComponentsJobFormVm, job: Protocol.Job?): ()
    saved_git = nil
    if not job then
        return
    end
    form.main_service = job.main_service or ""
    local kind, hours, hour, minute, weekday =
        H.unpack_recurrence(job.recurrence)
    form.schedule_kind = kind
    form.hours = hours
    form.time = HourMinute.hour_minute_join(hour, minute)
    form.weekday = weekday
    local git = job.git_source
    saved_git = git
    if not git then
        form.compose = job.compose or ""
        return
    end
    form.source_kind = "git"
    form.git_provider_id = git.provider_id or ""
    form.git_branch = git.branch or ""
    form.git_branches = format.git_branches({}, git.branch)
    -- Até a lista chegar (e se ela não trouxer o gravado), vale o endereço.
    form.git_repo = git.url
    form.repo_query = git.url
    form.compose_path = git.compose_path or "docker-compose.yml"
    local api = Mod.client()
    if not api then
        return
    end
    local ok, response = api:rpc("GitProviderList")
    if ok and response.GitProviders then
        form.git_providers =
            H.as_list(format.git_providers(response.GitProviders))
    end
    if not git.provider_id then
        return
    end
    local repo_ok, repo_response =
        api:rpc { GitRepoList = { provider_id = git.provider_id } }
    if not (repo_ok and repo_response.GitRepos) then
        return
    end
    form.git_repos = H.as_list(format.git_repos(repo_response.GitRepos))
    for _, repo in ipairs(repo_response.GitRepos) do
        if format.is_same_repo(repo, git.url, git.repo_id) then
            -- Renomeado: o daemon já gravou o endereço novo ao listar.
            git.url = repo.clone_url
            form.git_repo = repo.full_name
            form.repo_query = repo.full_name
            local branch_ok, branch_response = api:rpc {
                GitBranchList = {
                    provider_id = git.provider_id,
                    repo_full_name = repo.full_name,
                },
            }
            if branch_ok and branch_response.GitBranches then
                form.git_branches = H.as_list(
                    format.git_branches(
                        branch_response.GitBranches,
                        git.branch
                    )
                )
            end
            break
        end
    end
end

function H.source_picked(form: ComponentsJobFormVm, kind: string): ()
    form.source_kind = kind
    if kind == "git" and Helpers.list_is_empty(form.git_providers) then
        local api = Mod.client()
        if not api then
            return
        end
        form.git_message = i18n.tr("carregando contas…")
        form.git_busy = true
        local git_provider_list_ok, git_provider_list_response =
            api:rpc("GitProviderList")
        form.git_busy = false
        if
            git_provider_list_ok and git_provider_list_response.GitProviders
        then
            form.git_providers = H.as_list(
                format.git_providers(git_provider_list_response.GitProviders)
            )
            form.git_message = ""
        else
            form.git_message = i18n.tr("erro ao listar contas conectadas")
        end
    end
end

function H.provider_picked(form: ComponentsJobFormVm, provider_id: string): ()
    form.git_provider_id = provider_id or ""
    form.git_repo = ""
    form.repo_query = ""
    form.git_repos = json.array({})
    form.git_branches = json.array({})
    local api = Mod.client()
    if not api or form.git_provider_id == "" then
        return
    end
    form.git_message = i18n.tr("carregando repositórios…")
    form.git_busy = true
    local git_repo_list_ok, git_repo_list_response = api:rpc {
        GitRepoList = { provider_id = form.git_provider_id },
    }
    form.git_busy = false
    if git_repo_list_ok and git_repo_list_response.GitRepos then
        form.git_repos =
            H.as_list(format.git_repos(git_repo_list_response.GitRepos))
        form.git_message = tostring(#git_repo_list_response.GitRepos)
            .. i18n.tr(" repositório(s)")
    else
        form.git_message = i18n.tr("erro ao listar repositórios")
    end
end

function H.repo_picked(form: ComponentsJobFormVm, full_name: string): ()
    if not full_name then
        return
    end
    form.git_repo = full_name
    form.repo_query = full_name
    local json_decode_ok, repos = Helpers.decode_list(form.git_repos)
    if json_decode_ok and type(repos) == "table" then
        for _, repo in ipairs(repos) do
            if
                repo.full_name == full_name
                and repo.default_branch
                and repo.default_branch ~= ""
            then
                form.git_branch = repo.default_branch
                break
            end
        end
    end
    form.git_branches = json.array({})
    local provider_id = form.git_provider_id or ""
    local api = Mod.client()
    if not api or provider_id == "" then
        return
    end
    form.git_message = i18n.tr("carregando branches…")
    form.git_busy = true
    local git_branch_list_ok, git_branch_list_response = api:rpc {
        GitBranchList = {
            provider_id = provider_id,
            repo_full_name = full_name,
        },
    }
    form.git_busy = false
    if git_branch_list_ok and git_branch_list_response.GitBranches then
        form.git_branches = H.as_list(
            format.git_branches(
                git_branch_list_response.GitBranches,
                form.git_branch
            )
        )
        form.git_message = ""
    else
        form.git_message = i18n.tr("erro ao listar branches")
    end
end

-- O que o formulário diz, validado; `nil` deixa o motivo em `form.failure`.
function H.collect(form: ComponentsJobFormVm): JobConfig?
    local main_service = Helpers.trim(form.main_service)
    if main_service == "" then
        form.failure = i18n.tr(
            "informe o main_service (nome do serviço dentro do compose)"
        )
        return nil
    end

    local compose = ""
    local git_source: Protocol.JobGitSource? = nil
    if form.source_kind == "git" then
        local branch = Helpers.trim(form.git_branch)
        if
            not Git.is_repo_chosen(form.repo_query, form.git_repo)
            or branch == ""
        then
            form.failure = i18n.tr("selecione repositório e branch")
            return nil
        end
        local compose_path = Helpers.trim(form.compose_path)
        if compose_path == "" then
            compose_path = "docker-compose.yml"
        end
        -- URL de clone vem da lista de repos já carregada (mesma resolução
        -- de gitea_repo_pick em handlers/services/services.luau).
        local url = ""
        local json_decode_ok, repos = Helpers.decode_list(form.git_repos)
        if json_decode_ok and type(repos) == "table" then
            for _, repo in ipairs(repos) do
                if repo.full_name == form.git_repo then
                    url = repo.clone_url or ""
                    break
                end
            end
        end
        if url == "" and saved_git and saved_git.url == form.git_repo then
            url = saved_git.url
        end
        if url == "" then
            form.failure = i18n.tr(
                "não foi possível resolver a URL do repositório — selecione "
                    .. "de novo"
            )
            return nil
        end
        git_source = {
            provider_id = form.git_provider_id ~= "" and form.git_provider_id
                or nil,
            url = url,
            branch = branch,
            username = nil,
            credentials = nil,
            compose_path = compose_path,
        }
    else
        compose = form.compose or ""
        if Helpers.trim(compose) == "" then
            form.failure = i18n.tr("cole o docker-compose.yml do job")
            return nil
        end
    end
    form.failure = ""

    -- O caminho de volta do <timeedit>: a chave única "HH:MM" vira os dois
    -- campos que Recurrence::Daily/Weekly declaram no daemon.
    local hour, minute = HourMinute.hour_minute_split(form.time)
    local recurrence: Protocol.Recurrence? = nil
    if form.schedule_kind == "interval" then
        recurrence = { IntervalHours = math.max(1, tonumber(form.hours) or 1) }
    elseif form.schedule_kind == "daily" then
        recurrence = {
            Daily = {
                hour = hour,
                minute = minute,
            },
        }
    elseif form.schedule_kind == "weekly" then
        recurrence = {
            Weekly = {
                weekday = tonumber(form.weekday) or 0,
                hour = hour,
                minute = minute,
            },
        }
    end

    if git_source and saved_git and saved_git.url == git_source.url then
        git_source.username = saved_git.username
        git_source.credentials = saved_git.credentials
    end

    return {
        compose = compose,
        git_source = git_source,
        main_service = main_service,
        recurrence = recurrence,
    }
end

return {
    store = Stores.of(Stores.job_form, Stores.job_form_shared),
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
        repo_query = "",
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
    init = function(vm: ComponentsJobFormVm)
        Stores.job_form_shared.set("weekdays", format.weekdays())
        if vm.props.mode == "edit" then
            local State = require("../../scripts/infra/state")
            H.load(vm, State.jobs_by_id[vm.props.job_id])
        end
    end,
    commands = {
        pick_source = function(vm: ComponentsJobFormVm, kind: string)
            H.source_picked(vm, kind)
        end,
        pick_provider = function(vm: ComponentsJobFormVm, provider_id: string)
            H.provider_picked(vm, provider_id)
        end,
        pick_repo = function(vm: ComponentsJobFormVm, full_name: string)
            H.repo_picked(vm, full_name)
        end,
        pick_kind = function(vm: ComponentsJobFormVm, kind: string)
            vm.schedule_kind = kind
        end,
        delete_env = function(_vm: ComponentsJobFormVm, index: string)
            require("../../scripts/domain/job_draft_env").delete(
                tonumber(index) or 0
            )
        end,
        create = function(vm: ComponentsJobFormVm)
            H.create(vm)
        end,
        save = function(vm: ComponentsJobFormVm)
            local config = H.collect(vm)
            if config then
                H.save(config)
            end
        end,
    },
}
