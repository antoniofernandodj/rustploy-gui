--!strict
--!nolint FunctionUnused
-- handlers/shell/stream.luau — consumidor do SSE de /api/events: aplica o
-- snapshot periódico (2s) e os eventos vivos do bus (métricas, logs, deploy).
-- Exporta open_stream/rebuild_lists/update_open_project/refresh_now para os
-- demais handlers (login, busca, abrir projeto, mutações que refletem na
-- hora).

local Protocol = require("../../types/protocol")
local SnapshotTypes = require("../../types/snapshot")
local Stores = require("../../infra/screen_stores")
local ProjectServices = Stores.project_services
local UpdatesShared2 = Stores.updates_shared_2
local Service = Stores.service
local RegistryStore = Stores.registry
local State = require("../../infra/state")
local Helpers = require("../../support/helpers")
local format = require("../../presentation/format")
local Infra = require("../../presentation/infra_view")
local Legacy = require("../../infra/net/legacy")
local Api = require("../../infra/net/api")
local Services = require("../services/services")
local ServiceJobs = require("../services/service_jobs")
local EnvRows = require("../projects/env_rows")
local DesktopLayout = require("desktop_layout")
local MiniApps = require("mini_apps")
local DesktopNotifications = require("../../domain/desktop_notifications")
local RepoRefs = require("../../presentation/repo_refs")

local MoveTarget = require("../projects/move_target")
local ProjectName = require("../../domain/project_name")
local InfraStore = require("../../domain/infra_store")
local ExplorerApi = require("explorer_api")

local M = {}

-- Uma tela que este módulo não pode requerer (ela o requer) e que se refaz com
-- o que chega do servidor.
type Listener = { snapshot: () -> (), metrics: () -> () }
local listeners: { [string]: Listener } = {}

--- Registra quem republica a visão `view`; só é chamado com ela na tela.
function M.listen(view: string, listener: Listener): ()
    listeners[view] = listener
end

local function listener(): Listener?
    return listeners[Stores.navigation.view or ""]
end

local function publish_monitoring(): ()
    Stores.monitoring.set(
        "monitoring",
        format.monitoring(State.last_pairs, State.metrics_by_id)
    )
end

local function publish_running(): ()
    local running, running_count = format.running(
        State.snap and State.snap.dashboard,
        State.metrics_by_id,
        State.search_term,
        State.running_revealed
    )
    Stores.running.set("running", running)
    Stores.running.set("running_count", running_count)
end

-- Reconstrói as listas filtradas pela busca a partir do último snapshot — sem
-- rede, para a busca filtrar na hora (equivalente ao antigo search_pairs).
local function rebuild_lists(): ()
    local snap = State.snap
    if not snap then
        return
    end
    local term = State.search_term
    Stores.deployments_2.set(
        "deployments",
        format.deployments(snap.deployments, term, State.last_pairs)
    )
    if Stores.navigation.view == "infra" then
        Infra.publish()
    end
    publish_running()
    -- As listas do Runtime (containers, imagens, volumes, redes) são do
    -- ViewModel de cada aba: elas se refazem a partir do snapshot quando esta
    -- revisão muda.
    Stores.runtime_shared.set {
        snap_rev = Stores.runtime_shared.snap_rev + 1,
    }
    RegistryStore.set(
        "registry_repos",
        format.registry_repos(snap.registry_repos, term)
    )
    -- Lista do select da sub-aba Registry do serviço: sem o filtro de busca.
    Stores.general.set(
        "registry_picker_repos",
        format.registry_repos(snap.registry_repos, nil)
    )
end
M.rebuild_lists = rebuild_lists

-- O projeto aberto nas Propriedades: descrição, variáveis e secrets.
local function update_open_project(): ()
    local snap = State.snap
    if not snap then
        return
    end
    local project_id = Stores.selection_project.selected_project_id or ""
    if project_id == "" then
        return
    end
    local found_project
    for _, project in ipairs(snap.projects or {}) do
        if project.id == project_id then
            found_project = project
            break
        end
    end
    if not found_project then
        return
    end
    local project_pairs = {}
    for _, last_pair in ipairs(State.last_pairs) do
        if last_pair.svc.spec.project_id == project_id then
            table.insert(project_pairs, last_pair)
        end
    end
    State.session.project_name = found_project.name
    State.session.project_description = found_project.description or ""
    -- Não pisar no que está sendo digitado
    -- (handlers/projects/projects.luau → project_description_change).
    if State.session.project_edit_pending ~= true then
        ProjectServices.set {
            edit_project_description = found_project.description or "",
        }
    end
    -- Destinos dos movimentos "↓ para o serviço" (abas Variáveis e Secrets do
    -- projeto). A primeira opção é o valor nulo (id vazio): selecionada, os
    -- botões ↓ ficam travados; qualquer serviço real os destrava.
    local service_options = json.array {
        { id = "", display = i18n.t("project_env.choose_service") },
    }
    local target_still_valid = false
    for _, last_pair in ipairs(project_pairs) do
        table.insert(
            service_options,
            { id = last_pair.svc.id, display = last_pair.svc.spec.name }
        )
        if last_pair.svc.id == MoveTarget.get() then
            target_still_valid = true
        end
    end
    Stores.move_target_picker.set {
        project_service_options = json.array(service_options),
    }
    if not target_still_valid then
        MoveTarget.set("")
    end
    -- Variáveis de ambiente do projeto (aba "Variáveis (N)"). Sem isto, a aba
    -- nasce "Variáveis ()" até a primeira edição.
    local project_env_vars = found_project.env_vars or {}
    local project_comments = found_project.env_comments or {}
    -- Via EnvRows: a lista ganha os campos editáveis de cada linha sem apagar
    -- um rascunho.
    EnvRows.publish(
        "project",
        format.env_json_with_comments(project_env_vars, project_comments)
    )
    -- O snapshot chega ~1x/s; se reescrevêssemos project_env_text (o value do
    -- textarea) toda vez, o que o usuário digita seria resetado. Só
    -- ressincroniza o editor .env quando ele está fechado.
    if not Helpers.is_true(Stores.project_env.project_env_text_open) then
        local project_dotenv =
            format.env_dotenv_with_comments(project_env_vars, project_comments)
        Stores.project_env.set("project_env_text", project_dotenv)
    end

    -- Aba "Secrets (N)": só os nomes — `projects[].secrets` vem do snapshot
    -- (ver http_api.rs::snapshot), nunca o valor. A mesma lista alimenta os
    -- chips de "usar secret" da aba Variáveis.
    local secrets = found_project.secrets or {}
    Stores.add_env_form_shared.set(
        "project_secrets",
        format.secret_rows(secrets, "project", State.revealed_secrets)
    )
    Stores.project_secrets_shared.set { project_secrets_count = #secrets }
    -- O "usar secret" de uma variável do projeto só oferece os secrets do
    -- projeto.
    local secret_options = {}
    for _, name in ipairs(secrets) do
        table.insert(secret_options, { name = name, label = name })
    end
    EnvRows.set_secret_options("project", secret_options)
end

M.update_open_project = update_open_project

-- Recomputa SÓ o resumo e a contagem dos jobs (tela global "Jobs")
-- a partir do último snapshot em cache — sem RPC. Chamada por
-- handlers/jobs/jobs.luau::job_run_now logo após tocar `State.jobs_inflight`,
-- pra o botão desabilitar na hora, sem esperar o round-trip do
-- `JobRunNow`/`refresh_now()`.
local function refresh_jobs_summary_local(): ()
    local snap = State.snap
    if not snap then
        return
    end
    local jobs_summary, jobs_count = format.job_summaries(
        snap.jobs,
        State.jobs_inflight,
        State.repo_refs_by_id
    )
    Stores.schedules.set("jobs_grid", format.job_grid(jobs_summary, true))
    Stores.schedules.set("jobs_count", jobs_count)
    Stores.job.set(
        "job_detail",
        format.job_detail(jobs_summary, Stores.selection_job.selected_job)
    )
    ServiceJobs.update()
end
M.refresh_jobs_summary_local = refresh_jobs_summary_local

local function refresh_deploy_engine_detail(active: { any }?): ()
    local detail_deployment_id = State.session.deploy_engine_detail_id
    if detail_deployment_id == nil or detail_deployment_id == "" then
        return
    end
    for _, info in ipairs(active or {}) do
        if info.service_id == detail_deployment_id then
            Stores.executando.set(
                "deploy_engine_detail_title",
                info.service_name
            )
            Stores.executando.set(
                "deploy_engine_detail_steps",
                format.deploy_engine_detail_steps(info)
            )
            Stores.executando.set(
                "deploy_engine_detail_rows",
                format.deploy_engine_detail(info)
            )
            return
        end
    end
    State.session.deploy_engine_detail_id = ""
    Stores.executando.set { deploy_engine_detail_open = false }
end
M.refresh_deploy_engine_detail = refresh_deploy_engine_detail

-- Preenche a aba Atualizações e o selo do Settings com um UpdateInfo. Vem do
-- CheckUpdate (handlers/settings/settings.luau::update_check) ou do campo
-- `update` do snapshot, que traz a última consulta do daemon, inclusive a
-- periódica (`[update] check_interval_hours`). Mora aqui, e não em settings,
-- porque settings já requer este módulo.
function M.apply_update_info(update_info: Protocol.UpdateInfo): ()
    State.update_checked_at = update_info.checked_at
    Stores.updates.set("update_current_version", update_info.current_version)
    Stores.updates.set("update_latest_version", update_info.latest_version)
    UpdatesShared2.set {
        update_is_available = update_info.is_update_available and true
            or false,
    }
    Stores.updates.set("update_release_url", update_info.release_url)
    Stores.updates.set(
        "update_checked_at_label",
        format.date_day_month_hour_minute(update_info.checked_at)
    )
    Stores.updates.set {
        update_message = if update_info.is_update_available
            then i18n.tr("Há uma versão nova: ") .. update_info.latest_version
            else i18n.tr("Você está na versão mais recente."),
    }
    if update_info.is_update_available and not MiniApps.is_mini_app() then
        DesktopNotifications.track_update(update_info.latest_version)
    end
end

-- Status do daemon (versão, uptime, contagem de serviços). Separado porque é a
-- seção que muda a TODO tick (uptime): com o patch do SSE, um tick em que só
-- ela (e o engine) mudou não refaz as listas.
local function apply_status_section(daemon_status: any): ()
    if daemon_status then
        Stores.shell.set { daemon_version = daemon_status.version or "" }
        Stores.service_shared_2.set(
            "daemon_uptime",
            format.format_uptime(daemon_status.uptime_secs)
        )
        Stores.service_shared_2.set(
            "services_label",
            (
                tostring(daemon_status.services_running or 0)
                .. "/"
                .. tostring(daemon_status.services_total or 0)
            )
        )
    end
end

--- O tempo do deploy em voo do serviço aberto, seja quem for que o disparou
--- (esta janela, outra, um webhook). O deploy recém-pedido por esta janela
--- pode ainda não estar no snapshot: ele não apaga o selo.
function M.publish_deploy_timer(active: { Protocol.ActiveDeployInfo }): ()
    local service_id = Stores.selection_service.selected_service or ""
    if service_id == "" then
        return
    end
    for _, deployment in ipairs(active) do
        if deployment.service_id == service_id then
            Service.set {
                service_deploy_running = true,
                service_deploy_elapsed = format.format_seconds(
                    deployment.elapsed_secs
                ),
            }
            return
        end
    end
    local requested_here = State.deploy_track.running
        and State.deploy_track.service_id == service_id
    if not requested_here then
        Service.set { service_deploy_running = false }
    end
end

-- Deploy Engine: contadores, fila e o cronômetro do deploy em voo. Também muda
-- a todo tick (uptime e `elapsed_secs`).
local function apply_engine_section(engine: any): ()
    if engine then
        Stores.deploy_engine_shared_3.set {
            deploy_engine_active_count = #(engine.active or {}),
        }
        Stores.deploy_engine.set {
            deploy_engine_success_24h = tostring(engine.successful_24h or 0),
            deploy_engine_failed_24h = tostring(engine.failed_24h or 0),
            deploy_engine_total_24h = tostring(engine.total_24h or 0),
        }
        Stores.deploy_engine.set(
            "deploy_engine_uptime",
            format.format_uptime(engine.uptime_secs)
        )
        Stores.executando.set(
            "deploy_engine_active",
            format.deploy_engine_active(engine.active, State.last_pairs)
        )
        M.refresh_deploy_engine_detail(engine.active)
        Stores.historico.set(
            "deploy_engine_recent",
            format.deploy_engine_recent(engine.recent, State.last_pairs)
        )
        Stores.deploy_engine_shared_2.set {
            deploy_engine_recent_count = #(engine.recent or {}),
        }
        -- Fila global (um por vez): itens esperando + estado pausado.
        Stores.fila.set(
            "deploy_engine_queued",
            format.deploy_engine_queued(engine.queued, State.last_pairs)
        )
        Stores.deploy_engine_shared.set {
            deploy_engine_queued_count = #(engine.queued or {}),
        }
        Stores.fila.set(
            "deploy_engine_paused",
            (engine.paused and true or false)
        )

        M.publish_deploy_timer(engine.active or {})
    end
end

-- Seções que mudam a todo tick e não afetam as listas: um patch só com elas
-- atualiza esses campos e para por aí (sem decodificar/refazer o resto).
local LIGHT_SECTIONS = { status = true, engine = true, notifications = true }

local function only_light_sections(changed: { [string]: boolean }): boolean
    for name in pairs(changed) do
        if not LIGHT_SECTIONS[name] then
            return false
        end
    end
    return true
end

local function is_infra_item(record: Protocol.Service): boolean
    local shared = record.spec.shared
    return shared ~= nil and shared.infra == true
end

-- Hospedeiro sem a marca: servidores antigos (Chiquitos) têm um projeto
-- "Infra" de antes do `infra_host`. Conta como do sistema quando todos os
-- serviços dele são itens da Infra; com qualquer outro serviço, continua à
-- vista (não se esconde trabalho de ninguém).
local function legacy_hosts(
    snapshot: SnapshotTypes.Snapshot
): { [string]: boolean }
    local items: { [string]: number } = {}
    local others: { [string]: boolean } = {}
    for _, entry in ipairs(snapshot.services or {}) do
        local record: Protocol.Service = entry.service
        local project_id = record.spec.project_id
        if is_infra_item(record) then
            items[project_id] = (items[project_id] or 0) + 1
        else
            others[project_id] = true
        end
    end
    local hosts: { [string]: boolean } = {}
    for _, project in ipairs(snapshot.projects or {}) do
        if
            ProjectName.reserved(project.name) == "Infra"
            and (items[project.id] or 0) > 0
            and not others[project.id]
        then
            hosts[project.id] = true
        end
    end
    return hosts
end

-- O que da lista de serviços muda o que a Infra mostra: quem existe, o estado
-- e quem é item. Mudou, a lista da Infra (InfraList) é buscada de novo — sem
-- isso, um item excluído (aqui, em outra janela ou na webui) seguia como
-- atalho nos projetos até reconectar.
local last_services_signature: string? = nil

local function services_signature(snapshot: SnapshotTypes.Snapshot): string
    local parts: { string } = {}
    for _, entry in ipairs(snapshot.services or {}) do
        local record: Protocol.Service = entry.service
        table.insert(
            parts,
            record.id
                .. "="
                .. tostring(record.status)
                .. (if is_infra_item(record) then "*" else "")
        )
    end
    table.sort(parts)
    return table.concat(parts, ";")
end

local function refresh_infra_if_services_changed(
    snapshot: SnapshotTypes.Snapshot
): ()
    if snapshot.services == nil then
        return
    end
    local signature = services_signature(snapshot)
    local previous = last_services_signature
    last_services_signature = signature
    if previous == nil or previous == signature then
        return
    end
    if not InfraStore.is_loaded() or not State.api then
        return
    end
    Infra.load()
    if Stores.navigation.view == "explorer" then
        ExplorerApi.get().publish()
    end
end

-- `changed`: as seções que um `snapshot_patch` trouxe (nil = snapshot
-- inteiro).
local function apply_snapshot(
    snapshot: SnapshotTypes.Snapshot,
    changed: { [string]: boolean }?
): ()
    -- O projeto que hospeda a Infra é do sistema: sai da lista aqui, na
    -- entrada, para nenhuma tela (árvore, seletores, menus) o oferecer.
    if changed == nil or changed.projects then
        local hosts = legacy_hosts(snapshot)
        local visible = {}
        for _, project in ipairs(snapshot.projects or {}) do
            if project.infra_host or hosts[project.id] then
                hosts[project.id] = true
            else
                table.insert(visible, project)
            end
        end
        snapshot.projects = json.array(visible)
        State.infra_hosts = hosts
    end
    State.snap = snapshot
    DesktopLayout.refresh()
    if changed == nil or changed.services then
        refresh_infra_if_services_changed(snapshot)
    end
    if changed == nil or changed.notifications then
        -- Só a janela principal avisa e tem o sininho; as outras recebem o
        -- mesmo snapshot.
        if not MiniApps.is_mini_app() then
            DesktopNotifications.track_server(snapshot.notifications)
        elseif Stores.navigation.view == "notifications" then
            require("../notifications/notifications").refresh()
        end
    end
    if changed ~= nil and only_light_sections(changed) then
        apply_status_section(snapshot.status)
        apply_engine_section(snapshot.engine)
        return
    end
    State.last_pairs = format.service_pair_list(snapshot.services)
    -- Selo "aquecido/frio": o daemon decide (ServiceWarmStatus), aqui só se
    -- anexa.
    local warm_by_id = {}
    for _, warm in ipairs(snapshot.service_warm or {}) do
        warm_by_id[warm.service_id] = warm
    end
    State.service_warm_by_id = warm_by_id
    State.repo_refs_by_id = RepoRefs.by_id(snapshot.repo_refs)
    -- Ausente num daemon antigo: aí não há o que avisar nem o que esquecer.
    if snapshot.repo_refs ~= nil and not MiniApps.is_mini_app() then
        DesktopNotifications.track_repo_problems(
            RepoRefs.notices(snapshot.repo_refs)
        )
    end
    -- Sincronização do estado com o git: serviços com "mudança pendente de
    -- deploy" (um commit externo mudou o declarado) e o resto da situação
    -- (aviso do topo, tela Settings → Sync, órfãos). Ver
    -- presentation/state_git.luau.
    local pending_by_id = format.state_git_pending_ids(snapshot.state_git)
    for _, last_pair in ipairs(State.last_pairs) do
        last_pair.warm = warm_by_id[last_pair.svc.id]
        last_pair.pending_deploy = pending_by_id[last_pair.svc.id] == true
    end
    local open_pending = pending_by_id[State.loaded_service_id]
    Service.set {
        service_pending_deploy_visible = open_pending == true and true
            or false,
    }
    Stores.publish_state_git(
        format.state_git_context(
            snapshot.state_git,
            snapshot.infra_audit,
            snapshot
        )
    )
    -- Só a janela principal avisa: as dos mini-apps recebem o mesmo snapshot.
    if snapshot.state_git and not MiniApps.is_mini_app() then
        DesktopNotifications.track_git_problem(
            Stores.state_git_alert.state_git_alert_message
        )
    end
    -- O formulário parte do que o daemon tem gravado, uma vez só (depois é do
    -- usuário).
    if
        snapshot.state_git ~= nil
        and State.session.state_git_form_loaded ~= true
    then
        local status = snapshot.state_git
        Stores.state_git.set {
            state_git_form_mode = status.mode or "off",
            state_git_form_remote = status.remote or "",
            state_git_form_branch = status.branch or "main",
            state_git_form_provider_id = status.provider_id or "",
        }
        State.session.state_git_form_loaded = true
    end
    local open_repo =
        RepoRefs.view(State.repo_refs_by_id[State.loaded_service_id])
    Service.set {
        service_repo_problem = open_repo.has_problem,
        service_repo_label = open_repo.label,
        service_repo_color = open_repo.color,
        service_repo_reason = open_repo.reason,
    }
    -- Detalhe do serviço aberto: o selo acompanha o snapshot.
    local open_warm = warm_by_id[State.loaded_service_id]
    local open_warm_label, open_warm_color =
        format.service_warm_status(open_warm)
    Service.set { service_warm_visible = open_warm ~= nil and true or false }
    Service.set("service_warm_label", open_warm_label)
    Service.set("service_warm_color", open_warm_color)
    Service.set {
        service_warm_reason = open_warm ~= nil
                and not open_warm.warming
                and format.warm_reason(open_warm.reason)
            or "",
    }

    apply_status_section(snapshot.status)
    apply_engine_section(snapshot.engine)

    -- Contagens.
    Stores.projects.set { services_count = #State.last_pairs }
    Stores.images_shared.set {
        runtime_images_count = #(snapshot.runtime_images or {}),
    }
    Stores.runtime_shared.set {
        runtime_volumes_count = #(snapshot.runtime_volumes or {}),
    }
    Stores.networks_shared.set {
        runtime_networks_count = #(snapshot.runtime_networks or {}),
    }
    Stores.containers_shared_2.set {
        runtime_containers_count = #(snapshot.runtime_containers or {}),
    }

    -- Registry OCI embutido: status/config vem sempre; tags de um repo
    -- específico são buscadas sob demanda (ver
    -- home/runtime/registry/registry.vm.luau), não fazem parte do snapshot.
    local registry_status = snapshot.registry_status
    if registry_status then
        RegistryStore.set {
            registry_status_enabled = registry_status.enabled == true,
        }
        RegistryStore.set(
            "registry_host",
            (registry_status.domain and registry_status.domain ~= "")
                    and registry_status.domain
                or ("127.0.0.1:" .. tostring(registry_status.port))
        )
        State.session.registry_loopback = "127.0.0.1:"
            .. tostring(registry_status.port)
        RegistryStore.set {
            registry_status_label = registry_status.enabled and (i18n.tr(
                "ativo em "
            ) .. RegistryStore.registry_host) or "desabilitado",
        }
        RegistryStore.set(
            "registry_storage_human",
            format.format_bytes(registry_status.storage_bytes or 0)
        )
        -- Retenção de tags: o formulário parte do salvo (retention_form).
        local retention = registry_status.retention
        if retention then
            RegistryStore.set {
                registry_retention_saved_enabled = retention.enabled == true,
                registry_retention_saved_keep_last = tostring(
                    retention.keep_last or 10
                ),
            }
        end
    end
    RegistryStore.set {
        registry_repos_count = #(snapshot.registry_repos or {}),
    }

    -- Ingress + Monitoring (não filtrados pela busca).
    local ingress, ingress_count = format.ingress(State.last_pairs)
    Stores.ingress.set("ingress", ingress)
    Stores.ingress.set("ingress_count", ingress_count)
    local host_ports, host_ports_count =
        format.host_ports(State.last_pairs, Stores.api.api_url)
    Stores.ingress.set("host_ports", host_ports)
    Stores.ingress.set("host_ports_count", host_ports_count)
    publish_monitoring()

    -- Jobs one-shot (tela global "Jobs"): guarda o Job cru por id
    -- (job_toggle precisa do compose/name/main_service completos pra
    -- reenviar o JobUpdate) e formata as linhas de exibição.
    local jobs_by_id = {}
    for _, job in ipairs(snapshot.jobs or {}) do
        jobs_by_id[job.job.id] = job.job
    end
    State.jobs_by_id = jobs_by_id
    local jobs_summary, jobs_count = format.job_summaries(
        snapshot.jobs,
        State.jobs_inflight,
        State.repo_refs_by_id
    )
    Stores.schedules.set("jobs_grid", format.job_grid(jobs_summary, true))
    Stores.schedules.set("jobs_count", jobs_count)
    Stores.job.set(
        "job_detail",
        format.job_detail(jobs_summary, Stores.selection_job.selected_job)
    )
    ServiceJobs.update()

    -- Só reescreve a aba quando o daemon consultou de novo (checked_at mudou).
    local update_info = snapshot.update
    if
        type(update_info) == "table"
        and update_info.checked_at ~= State.update_checked_at
    then
        M.apply_update_info(update_info)
    end

    rebuild_lists()
    update_open_project()
    local on_screen = listener()
    if on_screen then
        on_screen.snapshot()
    end
    Stores.executando_shared.set { data_loading = false }
end

-- Refresh imediato após uma mutação: pega o snapshot completo num único RPC (o
-- mesmo builder do SSE) e aplica, para a tela refletir na hora sem esperar o
-- tick de 2s. Chamado pelos handlers de criar/remover projeto/serviço.
local function refresh_now(): ()
    local api = State.api
    if not api then
        return
    end
    local snapshot_ok, snapshot_response = api:rpc("Snapshot")
    if snapshot_ok and snapshot_response.Snapshot then
        local json_decode_ok, decoded =
            pcall(json.decode, snapshot_response.Snapshot)
        if json_decode_ok and type(decoded) == "table" then
            apply_snapshot(decoded)
        end
    end
end
M.refresh_now = refresh_now

-- Limpeza em massa da tela Deployments: apaga (DeployDelete) todo deployment
-- em estado terminal Stopped/Failed do último snapshot recebido — em
-- andamento (Live e os estados intermediários) nunca são tocados, e o próprio
-- handler do daemon recusa apagar um deployment não-terminal como segunda
-- trava.
function M.deployments_clear_finished(): ()
    local confirmed = confirm {
        title = i18n.tr("Limpar deployments parados/falhos?"),
        message = i18n.tr(
            "Remove do histórico todo deployment em estado Stopped ou Failed, "
                .. "e seus build logs. Deployments em andamento não são "
                .. "afetados. Ação irreversível."
        ),
        confirm_label = i18n.tr("Limpar"),
        destructive = true,
    }

    if not confirmed then
        return
    end

    local api = State.api
    local snap = State.snap
    if not api or not snap then
        return
    end
    local deployment_ids = {}
    for _, deployment in ipairs(snap.deployments or {}) do
        local deployment_info = deployment.deployment
        if
            deployment_info
            and (
                deployment_info.state == "Stopped"
                or deployment_info.state == "Failed"
            )
        then
            table.insert(deployment_ids, deployment_info.id)
        end
    end
    if #deployment_ids == 0 then
        Stores.deployments_2.set {
            deployments_message = i18n.tr("nada para limpar"),
        }
        return
    end
    Stores.deployments_2.set {
        deployments_message = string.format(
            i18n.tr("removendo %d deployment(s)…"),
            #deployment_ids
        ),
    }
    local removed = 0
    local failed = 0
    for _, deployment_id in ipairs(deployment_ids) do
        local deleted = api:rpc_checked {
            DeployDelete = { deployment_id = deployment_id },
        }
        if deleted then
            removed = removed + 1
        else
            failed = failed + 1
        end
    end
    if failed == 0 then
        Stores.deployments_2.set {
            deployments_message = string.format(
                i18n.tr("%d removido(s)"),
                removed
            ),
        }
    else
        Stores.deployments_2.set {
            deployments_message = string.format(
                i18n.tr("%d removido(s), %d falharam"),
                removed,
                failed
            ),
        }
        toast {
            message = tostring(
                string.format(
                    i18n.tr("%d deployment(s) não puderam ser removidos"),
                    failed
                )
            ),
            kind = "error",
        }
    end
    refresh_now()
end

-- A central de notificações da área de trabalho: o começo e o fim de todo
-- deploy, inclusive o que chegou por webhook ou por outra pessoa. O daemon não
-- publica o estado `Pending` (o deployment já nasce nele): o começo é a
-- primeira transição não terminal, e o id evita repetir o aviso nas seguintes.
-- Só a janela principal avisa; as dos mini-apps ouvem o mesmo SSE.
type DeployEvent = {
    deployment_id: string,
    message: string?,
    service_id: string,
    state: Protocol.DeployState,
}

function M.notify_deploy(deploy_event: DeployEvent, service_name: string): ()
    if MiniApps.is_mini_app() then
        return
    end
    local deployment_id = tostring(deploy_event.deployment_id)
    local state = deploy_event.state
    local destination = {
        view = "explorer",
        target = "service|" .. deploy_event.service_id .. "|deployments",
    }
    if not format.deploy_state_terminal(state) then
        if state == "Draining" or state == "RollingBack" then
            return
        end
        local title = i18n.tr("Deploy iniciado")
        local body = i18n.tr("Deploy iniciado para ") .. service_name .. "."
        DesktopNotifications.alert(
            deployment_id .. ":started",
            title,
            body,
            destination
        )
        return
    end
    -- `Pruning` e `Stopped` falam do deployment anterior, que saiu do ar.
    if state == "Live" then
        DesktopNotifications.add(
            deployment_id .. ":finished",
            i18n.tr("Deploy concluído"),
            service_name .. i18n.tr(" está no ar e recebendo tráfego."),
            destination
        )
    elseif state == "Failed" then
        DesktopNotifications.add(
            deployment_id .. ":finished",
            i18n.tr("Deploy falhou"),
            service_name .. ": " .. tostring(deploy_event.message or state),
            destination
        )
    end
end

-- Redesenha a tela aberta com as métricas novas. O snapshot não serve de
-- gatilho: o daemon só o manda quando algo muda, e um servidor parado deixava
-- o Monitoring vazio.
local function publish_metrics(): ()
    if not State.snap then
        return
    end
    local view = Stores.navigation.view
    if view == "monitoring" then
        publish_monitoring()
    elseif view == "running" then
        publish_running()
    elseif view == "infra" then
        Infra.publish()
    end
    local on_screen = listener()
    if on_screen then
        on_screen.metrics()
    end
end

-- O daemon manda um evento por container, em sequência: uma republicação por
-- rodada basta.
local METRICS_DELAY_MS = 300
local metrics_scheduled = false

local function schedule_metrics(): ()
    if metrics_scheduled then
        return
    end
    metrics_scheduled = true
    after(METRICS_DELAY_MS, function(): ()
        metrics_scheduled = false
        publish_metrics()
    end)
end

-- Eventos vivos do bus: métricas e transições de deploy. Logs (runtime/build)
-- NÃO passam mais aqui — o daemon os tirou do firehose `/api/events` e os
-- serve por endpoints dedicados, consumidos só pelas janelas de log isoladas
-- (ver log_window.luau; open_logs_window / deployment_logs em
-- handlers/services/services.luau). Assim a janela principal não reprocessa
-- (reavalia) sua árvore inteira por linha.
local function apply_bus_event(bus_event: any): ()
    -- Eventos unit-variant chegam como string JSON (ex.:
    -- "DeployQueueChanged"), não table — tratados antes do guard de table
    -- abaixo.
    if bus_event == "DeployQueueChanged" then
        -- A fila global mudou: busca um snapshot fresco na hora, sem esperar o
        -- tick de 2s.
        refresh_now()
        return
    end
    if type(bus_event) ~= "table" then
        return
    end
    if bus_event.ServiceWarmChanged then
        local service_warm_event = bus_event.ServiceWarmChanged
        if
            not service_warm_event.warming
            and service_warm_event.success == false
        then
            local failure = service_warm_event.error
                    and (" — " .. tostring(service_warm_event.error))
                or ""
            toast {
                message = tostring(
                    i18n.tr("falha ao aquecer o serviço") .. failure
                ),
                kind = "error",
            }
        end
        refresh_now()
    elseif bus_event.JobWarmChanged then
        local warm_event = bus_event.JobWarmChanged
        if not warm_event.warming then
            local warmed_job = State.jobs_by_id[warm_event.job_id]
            local warmed_job_name = warmed_job and warmed_job.name or "job"
            if warm_event.success then
                toast {
                    message = tostring(warmed_job_name .. " aquecido"),
                    kind = "success",
                }
            else
                local failure = warm_event.error
                        and (" — " .. tostring(warm_event.error))
                    or ""
                toast {
                    message = tostring(
                        warmed_job_name
                            .. i18n.tr(": falha ao aquecer")
                            .. failure
                    ),
                    kind = "error",
                }
            end
        end
        refresh_now()
    elseif bus_event.RuntimeCleanupCompleted then
        -- Settings.luau não é `require`ado aqui de propósito: ele já requer
        -- este arquivo (`Stream = require("stream")`), e um require cíclico
        -- devolveria um módulo incompleto. Atualiza os 3 campos direto.
        local cleanup_event = bus_event.RuntimeCleanupCompleted
        Stores.maintenance.set { runtime_cleanup_running = false }
        Stores.maintenance.set(
            "runtime_cleanup_last_run_text",
            format.runtime_cleanup_last_run_summary({
                at = cleanup_event.at,
                results = cleanup_event.results,
            })
        )
        State.runtime_cleanup_last_run_at_raw = cleanup_event.at
    elseif bus_event.ContainerMetrics then
        local container_metrics = bus_event.ContainerMetrics
        if container_metrics.service_id then
            State.metrics_by_id[container_metrics.service_id] =
                container_metrics
            schedule_metrics()
        end
    elseif bus_event.SystemMetrics then
        local system_metrics = bus_event.SystemMetrics
        local function percent(used: number?, total: number?): number
            local value = if total
                    and total > 0
                    and used
                then (used / total) * 100
                else 0
            return math.max(0, math.min(100, math.floor(value + 0.5)))
        end
        Stores.monitoring.set {
            host_cpu_percent = percent(system_metrics.cpu_percent, 100),
            host_memory_percent = percent(
                system_metrics.mem_used_bytes,
                system_metrics.mem_total_bytes
            ),
            host_disk_percent = percent(
                system_metrics.disk_used_bytes,
                system_metrics.disk_total_bytes
            ),
        }
        Stores.desktop.set {
            desktop_server_clock = format.server_clock(
                system_metrics.server_time,
                system_metrics.timestamp
            ),
        }
        Stores.monitoring.set {
            host_cpu = string.format(
                "%.0f%%",
                system_metrics.cpu_percent or 0
            ),
        }
        Stores.monitoring.set(
            "host_memory",
            (
                format.format_bytes(system_metrics.mem_used_bytes)
                .. " / "
                .. format.format_bytes(system_metrics.mem_total_bytes)
            )
        )
        Stores.monitoring.set(
            "host_disk",
            (
                format.format_bytes(system_metrics.disk_used_bytes)
                .. " / "
                .. format.format_bytes(system_metrics.disk_total_bytes)
            )
        )
        Stores.monitoring.set {
            host_load = string.format(
                "%.2f %.2f %.2f",
                system_metrics.load_avg_1 or 0,
                system_metrics.load_avg_5 or 0,
                system_metrics.load_avg_15 or 0
            ),
        }
    elseif bus_event.DeployStateChanged then
        local deploy_event = bus_event.DeployStateChanged
        local service_name = deploy_event.service_id
        for _, entry in ipairs((State.snap and State.snap.services) or {}) do
            if entry.service.id == deploy_event.service_id then
                service_name = entry.service.spec.name
                break
            end
        end
        M.notify_deploy(deploy_event, service_name)
        -- Só conta o deployment que ESTE cliente disparou e que ainda está em
        -- voo. Casar só pelo serviço não basta: ao promover o novo deploy, o
        -- daemon publica `Pruning` para o ANTERIOR (mesmo service_id), e o
        -- reconcile/Stop publicam `Stopped` para o que estava no ar. Antes
        -- disto o `Pruning` do antigo chegava logo depois do `Live` e religava
        -- o selo "⏱" e a mensagem "deploy · Pruning" no cabeçalho, que ficavam
        -- presos lá; e parar o serviço depois de um deploy notificava
        -- "Deploy falhou: Stopped".
        local deploy_track = State.deploy_track
        local is_tracked_deploy = deploy_track.running
            and deploy_event.service_id == deploy_track.service_id
            and (
                deploy_track.deployment_id == ""
                or deploy_event.deployment_id == deploy_track.deployment_id
            )
        if is_tracked_deploy then
            local terminal = format.deploy_state_terminal(deploy_event.state)
            if terminal then
                State.deploy_track.running = false
                local live = deploy_event.state == "Live"
                -- Notificação NATIVA DO SO no desfecho: o usuário disparou o
                -- deploy e provavelmente foi fazer outra coisa — o toast
                -- (dentro da janela) não seria visto. Emitida sempre,
                -- independente da tela/serviço selecionado (por isso fora do
                -- gate de selected_service abaixo). app_name = "Rustploy" (não
                -- o nome do binário "rustploy-gui"): há desktops (ex.: certos
                -- GNOME/extensões) que descartam a notificação quando o
                -- app_name casa com um .desktop instalado — o nome de exibição
                -- evita isso. Ver glacier-ui 0.43 e docs/notificacao-so.md.
                service_name = State.deploy_track.name
                if service_name == "" then
                    service_name = i18n.tr("serviço")
                end
                -- `d.message` é o MOTIVO da falha (o texto do Docker, o
                -- healthcheck que não passou…). O evento sempre o carregou;
                -- era este consumidor que o descartava, e a notificação dizia
                -- só "Failed" — o usuário ficava sem hipótese nenhuma. Ver
                -- docs/arquivo/plano-erro-de-deploy-invisivel.md.
                local failure_reason =
                    format.short_reason(deploy_event.message)
                if live then
                    notify {
                        title = i18n.tr("Deploy concluído"),
                        body = service_name
                            .. i18n.tr(" está no ar e recebendo tráfego."),
                        app_name = "Rustploy",
                        icon = "rustploy-gui",
                    }
                else
                    notify {
                        title = i18n.tr("Deploy falhou"),
                        body = (
                            failure_reason ~= ""
                                and (service_name .. ": " .. failure_reason)
                            or (
                                service_name
                                .. ": "
                                .. tostring(deploy_event.state)
                                .. "."
                            )
                        ),
                        app_name = "Rustploy",
                        icon = "rustploy-gui",
                    }
                    -- Toast além da notificação do SO: quem está com a janela
                    -- aberta olhando o deploy não recebe notificação em alguns
                    -- desktops, e é justamente quem mais quer ver o motivo.
                    toast {
                        message = service_name
                            .. ": "
                            .. (
                                failure_reason ~= "" and failure_reason
                                or ("deploy " .. tostring(deploy_event.state))
                            ),
                        kind = "error",
                    }
                end
                if
                    deploy_event.service_id
                    == Stores.selection_service.selected_service
                then
                    Service.set { service_deploy_running = false }
                    local failed_message = if failure_reason ~= ""
                        then i18n.tr("deploy falhou: ") .. failure_reason
                        else "deploy: " .. tostring(deploy_event.state)
                    Stores.advanced_shared_2.set(
                        "service_action_message",
                        if live
                            then i18n.tr("deploy concluído")
                            else failed_message
                    )
                    Services.fetch_service_detail(deploy_event.service_id)
                end
            elseif
                deploy_event.service_id
                    == Stores.selection_service.selected_service
                and format.deploy_state_terminal(deploy_event.state)
            then
                -- Deploy que outro disparou: `Pruning` e `Stopped` falam do
                -- deployment anterior.
                if
                    deploy_event.state == "Live"
                    or deploy_event.state == "Failed"
                then
                    Service.set { service_deploy_running = false }
                    Stores.advanced_shared_2.set {
                        service_action_message = "",
                    }
                    Services.fetch_service_detail(deploy_event.service_id)
                end
            elseif
                deploy_event.service_id
                == Stores.selection_service.selected_service
            then
                Service.set { service_deploy_running = true }
                Stores.advanced_shared_2.set {
                    service_action_message = i18n.tr("deploy · ")
                        .. tostring(deploy_event.state),
                }
            end
        end
    end
end

-- Para os testes: o stream real só existe com servidor.
M.apply_bus_event = apply_bus_event

-- Abre a conexão SSE (chamado por connect(), em
-- handlers/shell/connection.luau, após a autenticação inicial dar certo). Os
-- callbacks vão inline: cada um é usado num lugar só, e a assinatura dos três
-- continua conferida contra o que o motor entrega sem precisar anotar variável
-- nenhuma — `glacier.d.luau` declara `sse(url, opts: StreamOptions?)`, então é
-- a própria chamada que checa a tabela literal contra `StreamOptions`.

-- Reconexão: uma queda de rede de poucos segundos não deve devolver a pessoa
-- ao login. Quando o stream cai com a sessão aberta, tenta de novo com espera
-- crescente (1, 2, 4, 8, 16 s); o daemon manda um snapshot ao reconectar, que
-- ressincroniza a tela. Esgotadas as tentativas, vale o caminho antigo
-- ("conexão encerrada" + login). Com o daemon se atualizando
-- (`restart_deadline`), as tentativas são a cada 5 s e só param no prazo.
local RECONNECT_DELAYS_MS = { 1000, 2000, 4000, 8000, 16000 }
local RESTART_DELAY_MS = 5000
local reconnect_attempts = 0

function M.open_stream(): ()
    if State.state_conn then
        return
    end

    -- `patch=1`: depois do primeiro snapshot, o daemon manda só as seções que
    -- mudaram (`snapshot_patch`). Um daemon antigo ignora o parâmetro e segue
    -- mandando o snapshot inteiro — o `snapshot` abaixo continua tratado.
    local sse_url = Stores.api.api_url .. "/api/events?patch=1&names=runtime"

    State.state_conn = sse(sse_url, {
        -- Cada evento SSE traz um `data:` JSON auto-descritivo com `kind`.
        -- Nota: o firehose /api/events não manda mais `bus_batch` (era só p/
        -- logs, que saíram daqui — ver apply_bus_event). Os lotes de log vivem
        -- no endpoint dedicado consumido pela janela isolada
        -- (log_window.luau).
        headers = Api.auth_headers(Stores.credential.api_token),

        on_message = function(data: string): ()
            local json_decode_ok, decoded = pcall(json.decode, data)
            if not json_decode_ok or type(decoded) ~= "table" then
                return
            end
            decoded = Legacy.frame(decoded)
            if decoded.kind == "snapshot" then
                reconnect_attempts = 0
                apply_snapshot(decoded)
            elseif decoded.kind == "snapshot_patch" then
                local snap = State.snap
                if snap == nil then
                    return
                end
                -- Junta as seções novas no último snapshot (seção trocada
                -- inteira; `removed` lista as que sumiram).
                local changed: { [string]: boolean } = {}
                for name, value in pairs(decoded) do
                    if name ~= "kind" and name ~= "removed" then
                        snap[name] = value
                        changed[name] = true
                    end
                end
                for _, name in ipairs(decoded.removed or {}) do
                    snap[name] = nil
                    changed[name] = true
                end
                apply_snapshot(snap, changed)
            elseif decoded.kind == "bus" then
                apply_bus_event(decoded.event)
            end
        end,

        on_error = function(error_message: string): ()
            Stores.login.set {
                status_line = "stream: " .. tostring(error_message),
            }
        end,

        on_close = function(): ()
            State.state_conn = nil
            if not Helpers.is_true(State.session.connected) then
                return
            end

            local restarting = os.time() < State.restart_deadline
            local delay = if restarting
                then RESTART_DELAY_MS
                else RECONNECT_DELAYS_MS[reconnect_attempts + 1]
            if delay ~= nil then
                if restarting then
                    Stores.login.set {
                        status_line = i18n.tr("Reiniciando o daemon…"),
                    }
                else
                    reconnect_attempts += 1
                    Stores.login.set {
                        status_line = string.format(
                            i18n.tr(
                                "conexão perdida — reconectando (%d/%d)…"
                            ),
                            reconnect_attempts,
                            #RECONNECT_DELAYS_MS
                        ),
                    }
                end
                after(delay, function(): ()
                    if
                        Helpers.is_true(State.session.connected)
                        and State.api ~= nil
                        and State.state_conn == nil
                    then
                        M.open_stream()
                    end
                end)
                return
            end

            reconnect_attempts = 0
            Stores.login.set { status_line = i18n.tr("conexão encerrada") }
            State.session.connected = false
            Stores.navigation.set { screen = "login" }
        end,
    })
end

return M
