--!strict
--!nolint FunctionUnused
-- job_config.luau — o formulário de configuração de um job (fonte, main service,
-- recorrência). `form` é o `vm` de components/job_form.component.gv, que declara
-- os campos usados aqui.

local Helpers = require("../../support/helpers")
local format = require("../../presentation/format")
local HourMinute = require("../../support/hour_minute")

local M = {}

-- Fonte Git gravada no job aberto: a credencial dela continua se o repositório
-- não mudar.
local saved_git: any = nil

local function no_api(): any
    return nil
end

local get_api: () -> any = no_api

local function client(): any
    return get_api()
end

function M.setup(provider: () -> any): ()
    get_api = provider
end

local function as_list(value: any): any
    local ok, list = Helpers.decode_list(value)
    return json.array(ok and list or {})
end

-- Recorrência (Option<Recurrence>, externally-tagged) → (kind, hours, hour,
-- minute, weekday), pro formulário. Inverso do bloco em o envio.
local function unpack_recurrence(
    recurrence: any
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
function M.load(form: any, job: any): ()
    saved_git = nil
    if not job then
        return
    end
    form.main_service = job.main_service or ""
    local kind, hours, hour, minute, weekday = unpack_recurrence(job.recurrence)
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
    form.compose_path = git.compose_path or "docker-compose.yml"
    local api = client()
    if not api then
        return
    end
    local ok, response = api:rpc("GitProviderList")
    if ok and response.GitProviders then
        form.git_providers = as_list(format.git_providers(response.GitProviders))
    end
    if not git.provider_id then
        return
    end
    local repo_ok, repo_response =
        api:rpc { GitRepoList = { provider_id = git.provider_id } }
    if not (repo_ok and repo_response.GitRepos) then
        return
    end
    form.git_repos = as_list(format.git_repos(repo_response.GitRepos))
    for _, repo in ipairs(repo_response.GitRepos) do
        if repo.clone_url == git.url then
            form.git_repo = repo.full_name
            local branch_ok, branch_response = api:rpc {
                GitBranchList = {
                    provider_id = git.provider_id,
                    repo_full_name = repo.full_name,
                },
            }
            if branch_ok and branch_response.GitBranches then
                form.git_branches =
                    as_list(format.git_branches(branch_response.GitBranches))
            end
            break
        end
    end
end

-- ── Fonte do compose: Compose (colado) x Git (picker conta→repo→branch) ──
-- Idêntico a gitea_provider_pick/gitea_repo_pick de handlers/services/services.luau,
-- só que dentro desta janela isolada (não pode buscar no init(), mas ações
-- despachadas por clique/on_change chegam ao executor normalmente).

function M.source_picked(form: any, kind: string): ()
    form.source_kind = kind
    if kind == "git" and Helpers.list_is_empty(form.git_providers) then
        local api = client()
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
            form.git_providers =
                as_list(format.git_providers(git_provider_list_response.GitProviders))
            form.git_message = ""
        else
            form.git_message =
                i18n.tr("erro ao listar contas conectadas")
        end
    end
end

function M.provider_picked(form: any, provider_id: string): ()
    form.git_provider_id = provider_id or ""
    form.git_repo = ""
    form.git_repos = json.array({})
    form.git_branches = json.array({})
    local api = client()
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
            as_list(format.git_repos(git_repo_list_response.GitRepos))
        form.git_message = tostring(#git_repo_list_response.GitRepos)
            .. i18n.tr(" repositório(s)")
    else
        form.git_message = i18n.tr("erro ao listar repositórios")
    end
end

function M.repo_picked(form: any, full_name: string): ()
    if not full_name then
        return
    end
    form.git_repo = full_name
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
    local api = client()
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
        form.git_branches =
            as_list(format.git_branches(git_branch_list_response.GitBranches))
        form.git_message = ""
    else
        form.git_message = i18n.tr("erro ao listar branches")
    end
end

-- O que o formulário diz, validado; `nil` deixa o motivo em `form.failure`.
function M.collect(form: any): any
    local main_service = Helpers.trim(form.main_service)
    if main_service == "" then
        form.failure = i18n.tr(
            "informe o main_service (nome do serviço dentro do compose)"
        )
        return nil
    end

    local compose = ""
    local git_source: any = nil
    if form.source_kind == "git" then
        local branch = Helpers.trim(form.git_branch)
        if form.git_repo == "" or branch == "" then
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
        local json_decode_ok, repos =
            Helpers.decode_list(form.git_repos)
        if json_decode_ok and type(repos) == "table" then
            for _, repo in ipairs(repos) do
                if repo.full_name == form.git_repo then
                    url = repo.clone_url or ""
                    break
                end
            end
        end
        if url == "" then
            form.failure = i18n.tr(
                "não foi possível resolver a URL do repositório — selecione "
                    .. "de novo"
            )
            return nil
        end
        git_source = {
            provider_id = form.git_provider_id ~= ""
                    and form.git_provider_id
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
    local recurrence: any = nil
    if form.schedule_kind == "interval" then
        recurrence =
            { IntervalHours = math.max(1, tonumber(form.hours) or 1) }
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

    local source: any = git_source
    if source and saved_git and saved_git.url == source.url then
        source.username = saved_git.username
        source.credentials = saved_git.credentials
    end

    return {
        compose = compose,
        git_source = git_source,
        main_service = main_service,
        recurrence = recurrence,
    }
end

return M
