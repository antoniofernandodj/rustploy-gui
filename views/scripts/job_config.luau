--!strict
--!nolint FunctionUnused
-- job_config.luau — o formulário de configuração de um job (fonte, main service,
-- recorrência), usado pela janela "Novo job" e pela tela do job
-- (components/job_config.component.gv). Chaves `new_job_*`.

local Helpers = require("helpers")
local format = require("format")

local M = {}

-- Fonte Git gravada no job aberto: a credencial dela continua se o repositório
-- não mudar.
local saved_git: any = nil

local get_api: () -> any = function(): any
    return nil
end

local function client(): any
    return get_api()
end

function M.setup(provider: () -> any): ()
    get_api = provider
end

-- Recorrência (Option<Recurrence>, externally-tagged) → (kind, hours, hour,
-- minute, weekday), pro formulário. Inverso do bloco em new_job_create.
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

-- Valores de um formulário vazio.
function M.reset(): ()
    saved_git = nil
    ctx.new_job_source = "compose"
    ctx.new_job_compose = ""
    ctx.new_job_main_service = ""
    ctx.new_job_git_providers = json.array({})
    ctx.new_job_git_provider_id = ""
    ctx.new_job_git_repos = json.array({})
    ctx.new_job_git_repo = ""
    ctx.new_job_git_branches = json.array({})
    ctx.new_job_git_branch = ""
    ctx.new_job_compose_path = "docker-compose.yml"
    ctx.new_job_git_message = ""
    ctx.new_job_git_busy = false
    ctx.new_job_kind = "manual"
    ctx.new_job_hours = "6"
    -- Uma chave só, "HH:MM": quem edita o horário é o <timeedit>.
    ctx.new_job_time = "03:00"
    ctx.new_job_weekday = "0"
    ctx.weekdays = format.weekdays()
    ctx.new_job_error = ""
end

-- Preenche o formulário com um job existente. Para um job de Git, busca conta,
-- repositórios e branches (só a partir de uma ação, nunca no `init`).
function M.load(job: any): ()
    M.reset()
    ctx.new_job_main_service = job.main_service or ""
    local kind, hours, hour, minute, weekday = unpack_recurrence(job.recurrence)
    ctx.new_job_kind = kind
    ctx.new_job_hours = hours
    ctx.new_job_time = format.hour_minute_join(hour, minute)
    ctx.new_job_weekday = weekday
    local git = job.git_source
    saved_git = git
    if not git then
        ctx.new_job_compose = job.compose or ""
        return
    end
    ctx.new_job_source = "git"
    ctx.new_job_git_provider_id = git.provider_id or ""
    ctx.new_job_git_branch = git.branch or ""
    ctx.new_job_compose_path = git.compose_path or "docker-compose.yml"
    local api = client()
    if not api then
        return
    end
    local ok, response = api:rpc("GitProviderList")
    if ok and response.GitProviders then
        ctx.new_job_git_providers = format.git_providers(response.GitProviders)
    end
    if not git.provider_id then
        return
    end
    local repo_ok, repo_response =
        api:rpc { GitRepoList = { provider_id = git.provider_id } }
    if not (repo_ok and repo_response.GitRepos) then
        return
    end
    ctx.new_job_git_repos = format.git_repos(repo_response.GitRepos)
    for _, repo in ipairs(repo_response.GitRepos) do
        if repo.clone_url == git.url then
            ctx.new_job_git_repo = repo.full_name
            local branch_ok, branch_response = api:rpc {
                GitBranchList = {
                    provider_id = git.provider_id,
                    repo_full_name = repo.full_name,
                },
            }
            if branch_ok and branch_response.GitBranches then
                ctx.new_job_git_branches =
                    format.git_branches(branch_response.GitBranches)
            end
            break
        end
    end
end

-- ── Fonte do compose: Compose (colado) x Git (picker conta→repo→branch) ──
-- Idêntico a gitea_provider_pick/gitea_repo_pick de handlers/services.luau,
-- só que dentro desta janela isolada (não pode buscar no init(), mas ações
-- despachadas por clique/on_change chegam ao executor normalmente).

function new_job_source(kind: string): ()
    ctx.new_job_source = kind
    if kind == "git" and Helpers.list_is_empty(ctx.new_job_git_providers) then
        local api = client()
        if not api then
            return
        end
        ctx.new_job_git_message = i18n.tr("carregando contas…")
        ctx.new_job_git_busy = true
        local git_provider_list_ok, git_provider_list_response =
            api:rpc("GitProviderList")
        ctx.new_job_git_busy = false
        if
            git_provider_list_ok and git_provider_list_response.GitProviders
        then
            ctx.new_job_git_providers =
                format.git_providers(git_provider_list_response.GitProviders)
            ctx.new_job_git_message = ""
        else
            ctx.new_job_git_message =
                i18n.tr("erro ao listar contas conectadas")
        end
    end
end

function new_job_git_provider_pick(provider_id: string): ()
    ctx.new_job_git_provider_id = provider_id or ""
    ctx.new_job_git_repo = ""
    ctx.new_job_git_repos = json.array({})
    ctx.new_job_git_branches = json.array({})
    local api = client()
    if not api or ctx.new_job_git_provider_id == "" then
        return
    end
    ctx.new_job_git_message = i18n.tr("carregando repositórios…")
    ctx.new_job_git_busy = true
    local git_repo_list_ok, git_repo_list_response = api:rpc {
        GitRepoList = { provider_id = ctx.new_job_git_provider_id },
    }
    ctx.new_job_git_busy = false
    if git_repo_list_ok and git_repo_list_response.GitRepos then
        ctx.new_job_git_repos =
            format.git_repos(git_repo_list_response.GitRepos)
        ctx.new_job_git_message = tostring(#git_repo_list_response.GitRepos)
            .. i18n.tr(" repositório(s)")
    else
        ctx.new_job_git_message = i18n.tr("erro ao listar repositórios")
    end
end

function new_job_git_repo_pick(full_name: string): ()
    if not full_name then
        return
    end
    ctx.new_job_git_repo = full_name
    local json_decode_ok, repos = Helpers.decode_list(ctx.new_job_git_repos)
    if json_decode_ok and type(repos) == "table" then
        for _, repo in ipairs(repos) do
            if
                repo.full_name == full_name
                and repo.default_branch
                and repo.default_branch ~= ""
            then
                ctx.new_job_git_branch = repo.default_branch
                break
            end
        end
    end
    ctx.new_job_git_branches = json.array({})
    local provider_id = ctx.new_job_git_provider_id or ""
    local api = client()
    if not api or provider_id == "" then
        return
    end
    ctx.new_job_git_message = i18n.tr("carregando branches…")
    ctx.new_job_git_busy = true
    local git_branch_list_ok, git_branch_list_response = api:rpc {
        GitBranchList = {
            provider_id = provider_id,
            repo_full_name = full_name,
        },
    }
    ctx.new_job_git_busy = false
    if git_branch_list_ok and git_branch_list_response.GitBranches then
        ctx.new_job_git_branches =
            format.git_branches(git_branch_list_response.GitBranches)
        ctx.new_job_git_message = ""
    else
        ctx.new_job_git_message = i18n.tr("erro ao listar branches")
    end
end

function new_job_kind(kind_choice: string): ()
    ctx.new_job_kind = kind_choice
end

-- Órfão desde que o seletor de dia da semana virou um <radiogroup> — mesma
-- história do `docker_cleanup_weekday` em handlers/settings.luau.
-- function new_job_weekday(w: string): ()
--     ctx.new_job_weekday = w
-- end

-- O que o formulário diz, validado; `nil` deixa o motivo em `new_job_error`.
function M.collect(): any
    local main_service = Helpers.trim(ctx.new_job_main_service)
    if main_service == "" then
        ctx.new_job_error = i18n.tr(
            "informe o main_service (nome do serviço dentro do compose)"
        )
        return nil
    end

    local compose = ""
    local git_source: any = nil
    if ctx.new_job_source == "git" then
        local branch = Helpers.trim(ctx.new_job_git_branch)
        if ctx.new_job_git_repo == "" or branch == "" then
            ctx.new_job_error = i18n.tr("selecione repositório e branch")
            return nil
        end
        local compose_path = Helpers.trim(ctx.new_job_compose_path)
        if compose_path == "" then
            compose_path = "docker-compose.yml"
        end
        -- URL de clone vem da lista de repos já carregada (mesma resolução
        -- de gitea_repo_pick em handlers/services.luau).
        local url = ""
        local json_decode_ok, repos =
            Helpers.decode_list(ctx.new_job_git_repos)
        if json_decode_ok and type(repos) == "table" then
            for _, repo in ipairs(repos) do
                if repo.full_name == ctx.new_job_git_repo then
                    url = repo.clone_url or ""
                    break
                end
            end
        end
        if url == "" then
            ctx.new_job_error = i18n.tr(
                "não foi possível resolver a URL do repositório — selecione "
                    .. "de novo"
            )
            return nil
        end
        git_source = {
            provider_id = ctx.new_job_git_provider_id ~= ""
                    and ctx.new_job_git_provider_id
                or nil,
            url = url,
            branch = branch,
            username = nil,
            credentials = nil,
            compose_path = compose_path,
        }
    else
        compose = ctx.new_job_compose or ""
        if Helpers.trim(compose) == "" then
            ctx.new_job_error = i18n.tr("cole o docker-compose.yml do job")
            return nil
        end
    end
    ctx.new_job_error = ""

    -- O caminho de volta do <timeedit>: a chave única "HH:MM" vira os dois
    -- campos que Recurrence::Daily/Weekly declaram no daemon.
    local hour, minute = format.hour_minute_split(ctx.new_job_time)
    local recurrence: any = nil
    if ctx.new_job_kind == "interval" then
        recurrence =
            { IntervalHours = math.max(1, tonumber(ctx.new_job_hours) or 1) }
    elseif ctx.new_job_kind == "daily" then
        recurrence = {
            Daily = {
                hour = hour,
                minute = minute,
            },
        }
    elseif ctx.new_job_kind == "weekly" then
        recurrence = {
            Weekly = {
                weekday = tonumber(ctx.new_job_weekday) or 0,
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
