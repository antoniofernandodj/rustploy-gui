--!strict
--!nolint FunctionUnused
-- handlers/services/detail/detail.luau — o fetch completo do painel de detalhe do serviço.
-- Parte de handlers/services/services.luau (a fachada); as funções ficam em `M`
-- (detail/hub.luau), a tabela única que os consumidores e os testes enxergam.

local Common = require("common")
local State = require("../../../infra/state")
local InfraStore = require("../../../domain/infra_store")
local Infra = require("../../../presentation/infra_view")
local format = require("../../../presentation/format")
local History = require("../../shell/history")
local EnvRows = require("../../projects/env_rows")
local ServiceDescription = require("../service_description")
local ServiceJobs = require("../service_jobs")
local Healthcheck = require("../../../domain/healthcheck")
local ServiceRuntime = require("../../../domain/service_runtime")
local pre_deploy_checks_ids = Common.pre_deploy_checks_ids
local repo_full_name = Common.repo_full_name
local split_registry_image = Common.split_registry_image
local service_releases_by_id = Common.service_releases_by_id
local M = require("hub")

-- Abrir o detalhe de um serviço: navega e dispara o fetch (spec + logs +
-- deployments + provedores Git). O fetch suspende a corrotina, sem travar a
-- UI; service_loading=true segura os Selects até tudo chegar.
function M.open_service(service_id: string, tab_name: string?): ()
    History.push()
    State.revealed_secrets = {}
    ctx.selected_service = service_id
    ctx.view = "service"
    ctx.tab = tab_name or "general"
    -- A lista de execuções é do serviço anterior: limpa até a aba Logs
    -- recarregar.
    M.reset_log_executions()
    ctx.service_error = ""
    ctx.deployment_selected = ""
    ctx.service_action_message = ""
    ctx.service_action_color = "#8B949E"
    ctx.archive_upload_active = false
    ctx.archive_upload_percent = 0
    M.data_reset()
    if State.deploy_track.service_id ~= service_id then
        ctx.service_deploy_running = false
        ctx.service_deploy_elapsed = ""
    end
    ctx.service_loading = true
    ctx.release_diff_open = false
    ctx.service_is_infra = InfraStore.is_infra(service_id)
    Infra.load()
    M.fetch_service_detail(service_id)
end

-- Voltar (history.luau) reabre o serviço pelo mesmo caminho do clique — o
-- `ctx` ainda guarda o detalhe do ÚLTIMO serviço aberto — e devolve a aba em
-- que estava.
History.register("service", function(snap)
    local service_id = snap.selected_service or ""
    -- O detalhe ainda é o deste serviço (veio da tela de um job): só volta a
    -- mostrá-lo, já na aba certa, e atualiza por baixo.
    if State.loaded_service_id == service_id then
        ctx.selected_service = service_id
        ctx.tab = snap.tab
        ctx.service_is_infra = InfraStore.is_infra(service_id)
        -- a tela do job zera o serviço escolhido: a lista volta antes de aparecer
        ServiceJobs.update()
        ctx.view = "service"
        M.fetch_service_detail(service_id)
        return
    end
    M.open_service(service_id, snap.tab)
end)

-- One-shot: monta TODAS as chaves svc_*/f_* do painel de detalhe (equivalente
-- a net/services.rs::fetch_detail_inner).
function M.fetch_service_detail(service_id: string): ()
    local api = State.api
    if not api or service_id == "" then
        return
    end
    local service_get_ok, service_get_response =
        api:rpc { ServiceGet = { id = service_id } }
    if not service_get_ok or not service_get_response.Service then
        ctx.service_loading = false
        ctx.service_error = service_get_ok
                and i18n.tr("serviço não encontrado")
            or service_get_response
        return
    end
    local service_record = service_get_response.Service
    local spec = service_record.spec
    State.loaded_service_id = service_id

    -- Nome + env vars do projeto (ServiceGet só traz o id). As env vars do
    -- projeto são a base herdada por todos os serviços; usamos elas junto do
    -- serviço para montar a URL externa (ver merged_env abaixo).
    local project_name = spec.project_id
    local project_env = {}
    local snap = State.snap
    if snap then
        for _, project in ipairs(snap.projects or {}) do
            if project.id == spec.project_id then
                project_name = project.name
                project_env = project.env_vars or {}
                break
            end
        end
    end

    -- Runtime logs NÃO são carregados aqui: vivem só na janela isolada de logs
    -- (open_logs_window, que busca o próprio tail). A janela principal não os
    -- renderiza nem os transmite, para não pagar reavaliação por linha.
    local deployments = {}
    local deploy_history_ok, deploy_history_response =
        api:rpc { DeployHistory = { service_id = service_id, limit = 30 } }
    if deploy_history_ok and deploy_history_response.Deployments then
        deployments = deploy_history_response.Deployments
    end

    local status_label, status_color =
        format.status_label_color(service_record.status)
    local source_kind, source_detail, source_build =
        format.source_summary_parts(spec.source)

    -- Campos editáveis da aba General (source).
    local source_fields = {
        repo_url = "",
        branch = "",
        username = "",
        credentials = "",
        build_path = "",
        watch_paths = "",
        submodules = false,
        dockerfile = "",
        context_path = "",
        build_stage = "",
    }
    local compose_content = ""
    local provider_tab, gen_provider_id, bound_url = "git", "", ""
    if spec.source.Git then
        local git_source = spec.source.Git
        source_fields.repo_url = git_source.url or ""
        source_fields.branch = git_source.branch or ""
        source_fields.username = git_source.username or ""
        source_fields.credentials = git_source.credentials or ""
        source_fields.build_path = git_source.root_path or ""
        source_fields.watch_paths =
            table.concat(git_source.watch_paths or {}, ", ")
        source_fields.submodules = git_source.submodules == true
        source_fields.dockerfile = git_source.dockerfile_path or ""
        source_fields.context_path = git_source.build_context or ""
        source_fields.build_stage = git_source.build_stage or ""
        if git_source.provider_id and git_source.provider_id ~= "" then
            provider_tab, gen_provider_id, bound_url =
                "gitea", git_source.provider_id, git_source.url or ""
        end
    elseif spec.source.Registry then
        source_fields.repo_url = spec.source.Registry.image or ""
        provider_tab = "registry"
    elseif spec.source.Compose then
        compose_content = spec.source.Compose.content or ""
    end

    -- Rota primária (Connection) + provedores Gitea conectados.
    local routes = {}
    if spec.domains and #spec.domains > 0 then
        for _, domain in ipairs(spec.domains) do
            table.insert(routes, domain)
        end
    elseif spec.domain and spec.domain ~= "" then
        routes = { { domain = spec.domain, tls = spec.tls_enabled == true } }
    end
    local primary_route = routes[1]
    local pr_domain = primary_route and primary_route.domain or nil
    local pr_tls = primary_route and primary_route.tls == true or false

    ctx.service_loading = false
    ctx.service_error = ""
    ctx.service_id = service_record.id
    ctx.service_name = spec.name
    -- Aba General → "Nome do serviço": campo do form de rename + o aviso do
    -- que o rename muda (ou não) para este tipo de serviço.
    if Common.title_timers.save == nil then
        ctx.edit_service_name = spec.name
    end
    ctx.error_edit_service_name = ""
    if source_kind == "Compose" then
        ctx.service_rename_note = i18n.tr(
            "A stack e os volumes do Docker não mudam com o nome: os dados "
                .. "continuam os mesmos."
        )
    else
        ctx.service_rename_note = i18n.tr(
            "O hostname interno (rp_<nome>) só passa a valer no próximo "
                .. "deploy. Outros serviços que usam o nome antigo em "
                .. "variáveis de ambiente precisam ser atualizados."
        )
    end
    ctx.service_project = project_name
    ctx.service_project_id = spec.project_id
    ctx.service_status_label = status_label
    ctx.service_status_color = status_color
    -- Containers reais em execução: o snapshot (State.snap) anexa a lista a
    -- cada serviço; buscamos pelo id (ServiceGet não carrega essa informação).
    local service_containers = {}
    if snap then
        for _, service in ipairs(snap.services or {}) do
            if service.service and service.service.id == service_id then
                service_containers = service.service.containers or {}
                break
            end
        end
    end
    ctx.service_containers = format.containers(service_containers)
    ctx.service_containers_count = #service_containers
    ctx.service_source_kind = source_kind
    ctx.service_source_detail = source_detail
    ctx.service_compose_original = compose_content
    ServiceDescription.load(service_record.id, spec.description)
    ctx.service_build = source_build
    ctx.service_port = tostring(spec.port)
    ctx.service_host_port = spec.host_port and tostring(spec.host_port)
        or "—"
    ctx.service_domain = pr_domain or "—"
    ctx.service_tls = pr_tls and "enabled" or "disabled"
    ctx.service_replicas = tostring(spec.replicas)
    ctx.service_domains = format.domains_json(spec)
    ctx.service_domains_count = #routes
    ctx.service_tcp_ports = format.tcp_ports_json(spec, ctx.api_url)
    ctx.service_tcp_ports_count = #format.tcp_routes(spec)
    -- Credenciais para a URL externa: mesma fusão que o daemon faz em
    -- resolve_env (projeto = base, serviço sobrescreve). Serviços Compose de
    -- banco têm spec.env_vars vazio — os ${POSTGRES_*} vêm do projeto. Como
    -- env_plain retorna o primeiro match por chave, o serviço vem primeiro.
    local merged_env = {}
    for _, env_var in ipairs(spec.env_vars or {}) do
        table.insert(merged_env, env_var)
    end
    for _, env_var in ipairs(project_env) do
        table.insert(merged_env, env_var)
    end
    -- Valor completo (`*_url`) alimenta o clipboard; `*_url_short` é o que a
    -- markup exibe, truncado para não empurrar o botão "Copiar" para fora.
    ctx.service_external_url = format.external_url(
        pr_domain,
        pr_tls,
        spec.host_port,
        spec.product,
        ctx.api_url,
        merged_env
    )
    ctx.service_external_url_short =
        format.ellipsis(ctx.service_external_url, 20)
    -- Internal URL vem pronta do daemon (`shared::connection`): host real,
    -- usuário/senha/database. `format.internal_url` fica só de fallback.
    local service_connection_info_ok, service_connection_info_response =
        api:rpc { ServiceConnectionInfo = { service_id = service_id } }
    if
        service_connection_info_ok
        and type(service_connection_info_response) == "table"
        and service_connection_info_response.ConnectionInfo
    then
        ctx.service_internal_url =
            service_connection_info_response.ConnectionInfo.internal_url
    else
        local compose_src = spec.source.Compose
        local compose_host = compose_src
                and format.compose_host(
                    compose_src.content,
                    compose_src.ingress_service
                )
            or nil
        ctx.service_internal_url = format.internal_url(
            spec.product,
            format.safe_name(spec.name),
            spec.port,
            compose_host
        )
    end
    ctx.service_internal_url_short =
        format.ellipsis(ctx.service_internal_url, 20)
    ctx.service_database_kind = spec.product or "—"
    M.load_shared_state(spec, service_id)
    M.load_migration_state(spec, service_id, project_env)
    ctx.service_healthcheck = format.healthcheck_summary(spec.healthcheck)
    ctx.service_healthcheck_form =
        json.encode(Healthcheck.form(spec.healthcheck))
    ctx.service_run_command = spec.run_command or "—"
    ctx.service_run_args = (spec.run_args and #spec.run_args > 0)
            and table.concat(spec.run_args, " ")
        or "—"
    -- Via EnvRows: a lista ganha os campos editáveis de cada linha sem apagar
    -- um rascunho.
    EnvRows.publish(
        "service",
        format.env_json_with_comments(spec.env_vars, spec.env_comments)
    )
    ctx.service_env_count = #(spec.env_vars or {})
    local dotenv =
        format.env_dotenv_with_comments(spec.env_vars, spec.env_comments)
    ctx.service_env_text = dotenv
    ctx.service_env_text_original = dotenv
    -- Secrets DESTE serviço (só os nomes; no deploy o de serviço vale antes do
    -- de projeto).
    local service_secret_names: { string } = {}
    local secret_list_ok, secret_list_response = api:rpc {
        SecretList = { project_id = spec.project_id, service_id = service_id },
    }
    if
        secret_list_ok
        and type(secret_list_response) == "table"
        and type(secret_list_response.SecretNames) == "table"
    then
        service_secret_names = secret_list_response.SecretNames
    end
    ctx.service_secrets = format.secret_rows(
        service_secret_names,
        service_id,
        State.revealed_secrets
    )
    ctx.service_secrets_count = #service_secret_names
    -- O "usar secret" de uma variável do serviço oferece os secrets dele e os
    -- do projeto — menos os do projeto que um do serviço com o mesmo nome
    -- esconde (no deploy o do serviço vale antes).
    local own_secret: { [string]: boolean } = {}
    local secret_options = {}
    for _, name in ipairs(service_secret_names) do
        own_secret[name] = true
        table.insert(secret_options, { name = name, label = name })
    end
    for _, project in ipairs(State.snap and State.snap.projects or {}) do
        if project.id == spec.project_id then
            for _, name in ipairs(project.secrets or {}) do
                if not own_secret[name] then
                    table.insert(secret_options, {
                        name = name,
                        label = name .. i18n.tr(" (projeto)"),
                    })
                end
            end
        end
    end
    EnvRows.set_secret_options("service", secret_options)
    local releases = {}
    local release_list_ok, release_list_response =
        api:rpc { ReleaseList = { service_id = service_id } }
    if release_list_ok and release_list_response.Releases then
        releases = release_list_response.Releases
    end
    table.clear(service_releases_by_id)
    for _, release in ipairs(releases) do
        service_releases_by_id[release.id] = release
    end
    ctx.service_deployments = format.deployments_detail(deployments, releases)
    M.publish_volumes(service_record)
    ctx.service_deployments_count = #deployments
    -- Webhook de deploy (aba Deployments). Só serviços Application (Git ou
    -- Registry) têm token, e ele nasce no PRIMEIRO deploy — antes disso o
    -- daemon devolve WebhookUrl=null e a UI mostra o aviso em vez da URL.
    ctx.service_webhook_supported = not spec.source.Compose
    ctx.service_webhook_url = ""
    ctx.service_webhook_url_short = ""
    if not spec.source.Compose then
        local get_webhook_url_ok, get_webhook_url_response =
            api:rpc { GetWebhookUrl = { service_id = service_id } }
        if
            get_webhook_url_ok
            and type(get_webhook_url_response) == "table"
            and get_webhook_url_response.WebhookUrl
        then
            M.set_webhook_url(get_webhook_url_response.WebhookUrl)
        end
    end
    -- Campos editáveis.
    ctx.service_form_host_port = spec.host_port and tostring(spec.host_port)
        or ""
    ctx.service_port_suggestions = "[]"
    ctx.service_port_suggestions_count = 0
    ctx.service_runtime_form = json.encode(ServiceRuntime.form(spec))
    -- Semente do formulário da aba General (reset_on do ViewModel).
    local current_image = spec.source.Registry and spec.source.Registry.image
        or ""
    local seed_repo, seed_tag = split_registry_image(current_image)
    ctx.service_general_seed = json.encode {
        service_id = service_id,
        compose = ctx.service_compose_original,
        repo_url = source_fields.repo_url,
        branch = source_fields.branch,
        username = source_fields.username,
        credentials = source_fields.credentials,
        build_path = source_fields.build_path,
        watch_paths = source_fields.watch_paths,
        submodules = source_fields.submodules and true or false,
        dockerfile = source_fields.dockerfile,
        context_path = source_fields.context_path,
        build_stage = source_fields.build_stage,
        general_port = tostring(spec.port),
        archive_path = "",
        account = gen_provider_id,
        account_repo = if gen_provider_id ~= ""
            then repo_full_name(bound_url)
            else "",
        image_repo = seed_repo,
        image_tag = seed_tag,
    }
    ctx.service_general_session = (tonumber(ctx.service_general_session) or 0)
        + 1
    ctx.provider_tab = provider_tab
    M.registry_picker_load(current_image)

    -- Jobs do projeto (aba Advanced → fila de pré-deploy check). Ver
    -- docs/arquivo/plano-pre-deploy-gate.md.
    local job_list_ok, job_list_response =
        api:rpc { JobList = { project_id = spec.project_id } }
    local project_jobs = job_list_ok and job_list_response.Jobs or nil
    ctx.pre_deploy_checks = format.pre_deploy_queue(spec, project_jobs)
    ctx.pre_deploy_checks_count = #(pre_deploy_checks_ids(spec))
    ctx.pre_deploy_available_jobs =
        format.pre_deploy_available(spec, project_jobs)
    ServiceJobs.update()

    -- Dependências e religamento no boot (aba Advanced). Os candidatos são os
    -- outros serviços do projeto.
    local project_service_list_ok, project_service_list_response =
        api:rpc { ServiceList = { project_id = spec.project_id } }
    local project_services = project_service_list_ok
            and project_service_list_response.Services
        or nil
    ctx.service_dependencies = format.dependency_rows(spec, project_services)
    ctx.service_dependency_options =
        format.dependency_options(spec, service_id, project_services)
    ctx.service_dependencies_count = #(spec.depends_on or {})

    -- Vínculos e "quem usa este serviço" (docs/plano-recursos-e-vinculos.md):
    -- os candidatos vêm de todos os projetos (snapshot), não só deste.
    M.refresh_links(spec, service_id)

    -- Toggle "aquecer depois da limpeza" (aba Advanced). A lista é do daemon
    -- (Command::WarmAfterCleanupTargets); o toggle grava na hora, em
    -- handlers/settings/settings.luau::service_warm_after_cleanup_toggle.
    local warm_targets_ok, warm_targets_response =
        api:rpc("WarmAfterCleanupTargets")
    if warm_targets_ok and warm_targets_response.WarmAfterCleanupTargets then
        State.warm_targets = warm_targets_response.WarmAfterCleanupTargets
    end
    local warm_choice = format.runtime_cleanup_service_warm_choice(
        State.warm_targets,
        service_id
    )
    ctx.service_warm_choice_present = warm_choice.present
    ctx.service_warm_after_cleanup = warm_choice.checked
    ctx.service_warm_choice_editable = warm_choice.editable
    ctx.service_warm_choice_locked = warm_choice.locked
    ctx.service_warm_choice_locked_reason = warm_choice.locked_reason

    -- Provedores Gitea conectados (para o picker de conta).
    local git_provider_list_ok, git_provider_list_response =
        api:rpc("GitProviderList")
    if git_provider_list_ok and git_provider_list_response.GitProviders then
        ctx.gitea_providers =
            format.git_providers(git_provider_list_response.GitProviders)
        ctx.gitea_count = #git_provider_list_response.GitProviders
        -- Serviço já ligado a um provedor: pré-carrega repos/branches.
        if gen_provider_id ~= "" then
            local git_repo_list_ok, git_repo_list_response =
                api:rpc { GitRepoList = { provider_id = gen_provider_id } }
            if git_repo_list_ok and git_repo_list_response.GitRepos then
                ctx.gitea_repos =
                    format.git_repos(git_repo_list_response.GitRepos)
                ctx.gitea_message = tostring(#git_repo_list_response.GitRepos)
                    .. i18n.tr(" repositório(s)")
                local full
                for _, git_repo in ipairs(git_repo_list_response.GitRepos) do
                    if git_repo.clone_url == bound_url then
                        full = git_repo.full_name
                        break
                    end
                end
                if full then
                    local git_branch_list_ok, git_branch_list_response =
                        api:rpc {
                            GitBranchList = {
                                provider_id = gen_provider_id,
                                repo_full_name = full,
                            },
                        }
                    if
                        git_branch_list_ok
                        and git_branch_list_response.GitBranches
                    then
                        ctx.gitea_branches = format.git_branches(
                            git_branch_list_response.GitBranches
                        )
                    end
                end
            end
        end
    end
end

return M
