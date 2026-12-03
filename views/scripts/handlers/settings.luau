--!strict
--!nolint FunctionUnused
-- handlers/settings.luau — Settings (Web Server) e Settings → Git (provedores
-- Gitea: conectar via OAuth/PAT, atualizar lista, remover).

local State = require("../state")
local Helpers = require("../helpers")
local format = require("../format")
local Stream = require("stream")

local M = {}

-- ── Settings (Web Server) ────────────────────────────────────────────────

-- Órfão desde que a aba virou <tabbar>: a barra grava `settings_tab` sozinha.
-- function settings_tab(t: string): ()
--     ctx.settings_tab = t
-- end

function settings_save(): ()
    local api = State.api
    if not api then
        return
    end
    local email = Helpers.trim(ctx.server_settings_email)
    local registry_domain = Helpers.trim(ctx.server_settings_registry_domain)
    ctx.settings_message = i18n.tr("salvando…")
    local set_daemon_settings_ok, set_daemon_settings_response =
        api:rpc_checked {
            SetDaemonSettings = {
                acme_email = (email ~= "" and email or nil),
                registry_domain = (
                    registry_domain ~= "" and registry_domain or nil
                ),
            },
        }
    ctx.settings_message = set_daemon_settings_ok
            and i18n.tr("configurações salvas")
        or ("erro: " .. set_daemon_settings_response)
    if set_daemon_settings_ok then
        toast {
            message = tostring(i18n.tr("Configurações salvas")),
            kind = "success",
        }
    else
        toast {
            message = tostring(set_daemon_settings_response),
            kind = "error",
        }
    end
end

-- ── Settings → Git (provedores Gitea / GitHub) ───────────────────────────

-- Órfão desde que a aba virou <tabbar>: a barra grava `git_provider_mode`
-- sozinha. function git_provider_mode(m: string): ()
--     ctx.git_provider_mode = m
-- end

-- Alterna o tipo de provedor (gitea | github) e recomputa a redirect URI, que
-- tem path por provedor (/oauth/gitea/callback vs /oauth/github/callback).
function git_provider_kind(selected_kind: string): ()
    local kind = (selected_kind == "github") and "github" or "gitea"
    ctx.git_provider_kind = kind
    ctx.git_provider_redirect =
        Helpers.oauth_redirect_uri(ctx.server_settings_public_base, kind)
    -- GitHub conecta ao github.com por padrão; Base URL só p/ Enterprise.
    if kind == "github" and Helpers.trim(ctx.git_provider_base_url) == "" then
        ctx.git_provider_name = (
            Helpers.trim(ctx.git_provider_name) == "" and "GitHub"
            or ctx.git_provider_name
        )
    end
end

local function git_provider_refresh_list(): ()
    local api = State.api
    if not api then
        return
    end
    local git_provider_list_ok, git_provider_list_response =
        api:rpc("GitProviderList")
    if git_provider_list_ok and git_provider_list_response.GitProviders then
        ctx.gitea_providers =
            format.git_providers(git_provider_list_response.GitProviders)
        ctx.gitea_count = tostring(#git_provider_list_response.GitProviders)
    end
end

-- Exposta para o nav: abrir Settings carrega a lista sem depender da aba Git.
M.git_provider_refresh_list = git_provider_refresh_list

function git_provider_refresh(): ()
    if not State.api then
        return
    end
    git_provider_refresh_list()
end

function git_provider_connect(): ()
    local api = State.api
    if not api then
        return
    end
    ctx.git_provider_oauth_url = ""
    local is_github = (ctx.git_provider_kind or "gitea") == "github"
    local kind_wire = is_github and "Github" or "Gitea"
    local label = is_github and "GitHub" or "Gitea"
    local base = Helpers.trim(ctx.git_provider_base_url)
    -- GitHub conecta ao github.com por padrão; a Base URL só é preenchida para
    -- GitHub Enterprise Server. Gitea sempre exige a Base URL.
    if base == "" then
        if is_github then
            base = "https://github.com"
        else
            ctx.git_provider_message = i18n.tr("informe a Base URL do Gitea")
            return
        end
    end
    local name = Helpers.trim(ctx.git_provider_name)
    if name == "" then
        name = label
    end
    local is_oauth = (ctx.git_provider_mode or "oauth") ~= "pat"
    local provider_command: any
    if is_oauth then
        local client_id = Helpers.trim(ctx.git_provider_client_id)
        local client_secret = ctx.git_provider_client_secret or ""
        if client_id == "" or Helpers.trim(client_secret) == "" then
            ctx.git_provider_message =
                i18n.tr("Client ID e Client Secret são obrigatórios")
            return
        end
        provider_command = {
            GitProviderCreate = {
                kind = kind_wire,
                name = name,
                base_url = base,
                auth_mode = "OAuth",
                oauth_client_id = client_id,
                oauth_client_secret = client_secret,
                pat = nil,
            },
        }
    else
        local personal_access_token = ctx.git_provider_personal_access_token
            or ""
        if Helpers.trim(personal_access_token) == "" then
            ctx.git_provider_message =
                i18n.tr("informe o Personal Access Token")
            return
        end
        provider_command = {
            GitProviderCreate = {
                kind = kind_wire,
                name = name,
                base_url = base,
                auth_mode = "Pat",
                oauth_client_id = nil,
                oauth_client_secret = nil,
                pat = personal_access_token,
            },
        }
    end
    ctx.git_provider_message = i18n.tr("conectando…")
    local rpc_ok, rpc_response = api:rpc(provider_command)
    if not rpc_ok or not rpc_response.GitProviderInfo then
        ctx.git_provider_message = i18n.tr("erro: ")
            .. (rpc_ok and i18n.tr("resposta inesperada") or rpc_response)
        return
    end
    local provider_id = rpc_response.GitProviderInfo.id
    if is_oauth then
        -- OAuth precisa de round-trip no navegador. O Luau não abre o browser;
        -- surface a URL para o usuário abrir (built-in open:<chave> no
        -- template) e depois clicar em "Atualizar lista".
        local git_o_auth_start_ok, git_o_auth_start_response =
            api:rpc { GitOAuthStart = { provider_id = provider_id } }
        if git_o_auth_start_ok and git_o_auth_start_response.OAuthUrl then
            ctx.git_provider_oauth_url = git_o_auth_start_response.OAuthUrl
            ctx.git_provider_message = i18n.tr("abra para autorizar: ")
                .. git_o_auth_start_response.OAuthUrl
        else
            ctx.git_provider_message =
                i18n.tr("provider criado; inicie o OAuth manualmente")
        end
    else
        ctx.git_provider_message = i18n.tr("conta ")
            .. label
            .. i18n.tr(" conectada ✓")
    end
    ctx.git_provider_name = ""
    ctx.git_provider_base_url = ""
    ctx.git_provider_client_id = ""
    ctx.git_provider_client_secret = ""
    ctx.git_provider_personal_access_token = ""
    git_provider_refresh_list()
end

-- Quem (serviço ou job) ainda clona com esta conta, como "projeto/nome" — do
-- snapshot. Sem a conta o próximo deploy deles falha no clone. O daemon também
-- recusa a remoção (`InUse`) sem `force`.
local function git_provider_users(provider_id: string): { string }
    local snap: any = State.snap
    local project_names: { [string]: string } = {}
    for _, project in ipairs((snap and snap.projects) or {}) do
        project_names[project.id] = project.name
    end
    local users: { string } = {}
    for _, entry in ipairs((snap and snap.services) or {}) do
        local spec = entry.service and entry.service.spec
        local git = spec and spec.source and spec.source.Git
        if git and git.provider_id == provider_id then
            table.insert(
                users,
                tostring(entry.project_name) .. "/" .. tostring(spec.name)
            )
        end
    end
    for _, job in State.jobs_by_id do
        if job.git_source and job.git_source.provider_id == provider_id then
            table.insert(
                users,
                (project_names[job.project_id] or tostring(job.project_id))
                    .. "/"
                    .. tostring(job.name)
                    .. " (job)"
            )
        end
    end
    table.sort(users)
    return users
end

function git_provider_delete(provider_id: string): ()
    local api = State.api
    if not api then
        return
    end
    local users = git_provider_users(provider_id)
    if #users > 0 then
        local confirmed = confirm {
            title = i18n.tr("Remover a conta Git?"),
            message = i18n.tr("Esta conta é usada por ")
                .. tostring(#users)
                .. i18n.tr(" item(ns): ")
                .. table.concat(users, ", ")
                .. i18n.tr(
                    ". Sem ela, eles deixam de conseguir clonar o repositório "
                        .. "até serem reapontados para outra conta (aba "
                        .. "General → Git de cada serviço)."
                ),
            confirm_label = i18n.tr("Remover mesmo assim"),
            destructive = true,
        }
        if not confirmed then
            return
        end
    elseif
        not confirm {
            title = i18n.tr("Remover a conta Git?"),
            message = i18n.tr(
                "A conta será removida deste servidor. Nenhum serviço ou job a usa hoje."
            ),
            confirm_label = i18n.tr("Remover"),
            destructive = true,
        }
    then
        return
    end
    local git_provider_delete_ok, git_provider_delete_response =
        api:rpc_checked {
            GitProviderDelete = { id = provider_id, force = #users > 0 },
        }
    ctx.git_provider_message = git_provider_delete_ok
            and i18n.tr("provider removido")
        or ("erro: " .. git_provider_delete_response)
    if not git_provider_delete_ok then
        toast {
            message = tostring(git_provider_delete_response),
            kind = "error",
        }
    end
    git_provider_refresh_list()
end

-- ── Settings → Sincronização → Baixar a infra ────────────────────────────
--
-- O daemon devolve os MESMOS arquivos que o `state_git` grava no repositório
-- (`InfraFiles`: settings.yml, providers.yml, projects/<id>/project.yml…), com
-- os secrets como ENC[age:…]. Aqui só viram um `.zip` (`zip_write` do motor,
-- glacier-ui 0.123+) no caminho escolhido no diálogo nativo do SO. Não há
-- importar: restaurar é pôr a árvore num repositório e sincronizar.

function infra_download(): ()
    local api = State.api
    if not api then
        return
    end

    -- `save_file` (SUSPENDE): o usuário escolhe o caminho do .zip.
    local zip_path = save_file {
        title = i18n.tr("Baixar a infra"),
        default_name = "rustploy-infra.zip",
        filters = { { name = "Zip", extensions = { "zip" } } },
    }
    if not zip_path then
        return
    end
    if not string.match(zip_path, "%.zip$") then
        zip_path = zip_path .. ".zip"
    end

    ctx.infra_download_message = i18n.tr("baixando…")
    local infra_download_ok, infra_download_response =
        api:rpc_checked("InfraDownload")
    if
        not infra_download_ok
        or type(infra_download_response) ~= "table"
        or not infra_download_response.InfraFiles
    then
        ctx.infra_download_message = i18n.tr("erro: ")
            .. tostring(infra_download_response)
        toast { message = tostring(infra_download_response), kind = "error" }
        return
    end

    local entries = {}
    for _, file in ipairs(infra_download_response.InfraFiles) do
        table.insert(entries, { name = file.path, text = file.content })
    end
    local zip_write_ok, zip_write_error = zip_write(zip_path, entries)
    if not zip_write_ok then
        ctx.infra_download_message = i18n.tr("erro ao gravar o zip: ")
            .. tostring(zip_write_error)
        toast {
            message = i18n.tr("Falha ao gravar o zip: ")
                .. tostring(zip_write_error),
            kind = "error",
        }
        return
    end
    ctx.infra_download_message = i18n.tr("salvo em ") .. zip_path
    toast { message = i18n.tr("Infra baixada"), kind = "success" }
end

-- ── Settings → Manutenção (limpeza automática de Docker) ─────────────────
-- Ver docs/arquivo/plano-limpeza-automatica-docker.md. Config é um singleton do daemon
-- (não uma lista) — sem tabela própria, carregada/salva inteira a cada
-- Get/Set. `docker_cleanup_last_run_at_raw`/`dc_next_run_at_raw` são campos
-- "mudos" (não exibidos, só round-trip): preservam o `last_run_at` real entre
-- saves pra um agendamento `IntervalHours` não reiniciar a contagem toda vez
-- que o usuário aperta "Save" sem ter mudado nada de agendamento.

-- Recorrência (Option<Recurrence>, externally-tagged) → (kind, hours, hour,
-- minute, weekday) — mesmo formato de new_job_window.luau::unpack_recurrence,
-- mas aqui a recorrência nunca é `nil` (a config sempre tem uma, mesmo com o
-- interruptor geral desligado).
local function docker_cleanup_unpack_recurrence(recurrence: any): (
    string,
    string,
    string,
    string,
    string
)
    if recurrence ~= nil and recurrence.IntervalHours ~= nil then
        return "interval", tostring(recurrence.IntervalHours), "3", "0", "0"
    end
    if recurrence ~= nil and recurrence.Weekly ~= nil then
        return "weekly",
            "6",
            tostring(recurrence.Weekly.hour),
            tostring(recurrence.Weekly.minute),
            tostring(recurrence.Weekly.weekday)
    end
    if recurrence ~= nil and recurrence.Daily ~= nil then
        return "daily",
            "6",
            tostring(recurrence.Daily.hour),
            tostring(recurrence.Daily.minute),
            "0"
    end
    return "daily", "6", "3", "0", "0"
end

-- As flags vão como bool (Frente 1 da glacier-ui): o template testa `if = @x`, e
-- quem lê no Luau passa por `Helpers.is_true`, que aceita bool e texto.
local function docker_cleanup_apply_config(config: any): ()
    ctx.docker_cleanup_enabled = config.enabled == true
    ctx.docker_cleanup_containers = config.containers == true
    ctx.docker_cleanup_images = config.images == true
    ctx.docker_cleanup_images_all = config.images_all == true
    ctx.docker_cleanup_volumes = config.volumes == true
    ctx.docker_cleanup_volumes_all = config.volumes_all == true
    ctx.docker_cleanup_networks = config.networks == true
    ctx.docker_cleanup_build_cache = config.build_cache == true
    ctx.docker_cleanup_build_cache_older_than_hours =
        tostring(config.build_cache_older_than_hours or 168)
    ctx.docker_cleanup_images_older_than_hours =
        tostring(config.images_older_than_hours or 168)
    ctx.docker_cleanup_warm_after =
        tostring(config.warm_after_cleanup ~= false)
    local kind, hours, hour, minute, weekday =
        docker_cleanup_unpack_recurrence(config.recurrence)
    ctx.docker_cleanup_kind = kind
    ctx.docker_cleanup_hours = hours
    -- Uma chave só, "HH:MM", porque quem edita agora é o <timeedit> em
    -- home.component.gv. `docker_cleanup_unpack_recurrence` continua
    -- devolvendo hora e minuto separados (é o formato do daemon); a junção
    -- acontece aqui, na fronteira.
    ctx.docker_cleanup_time = format.hour_minute_join(hour, minute)
    ctx.docker_cleanup_weekday = weekday
    ctx.docker_cleanup_next_run_label = config.next_run_at
            and format.date_day_month_hour_minute(config.next_run_at)
        or "—"
    State.docker_cleanup_last_run_at_raw = config.last_run_at
end

-- ── Lista "aquecer depois da limpeza" (Command::WarmAfterCleanupTargets) ──
-- O daemon decide o padrão de cada item; aqui só exibe e manda a escolha.

-- Republica no ctx tudo que lê `State.warm_targets`: a lista da Manutenção e o
-- toggle da aba Advanced do serviço aberto.
local function warm_targets_publish(): ()
    local response = State.warm_targets
    local targets = response and response.targets or {}
    local rows = format.docker_cleanup_warm_target_rows(
        targets,
        State.warm_targets_pending
    )
    -- O checkbox lê uma chave do ctx: uma por item (o padrão `bind_` de
    -- handlers/env_rows.luau).
    for position, row in ipairs(rows) do
        if row.kind == "item" then
            local key = "warm_target_" .. tostring(position) .. "_checked"
            ctx[key] = row.checked
            row.bind_checked = key
        end
    end
    ctx.warm_targets = format.encode_array(rows)
    ctx.warm_targets_empty = (#targets == 0) and "true" or "false"
    local choice = format.docker_cleanup_service_warm_choice(
        response,
        ctx.service_id or ""
    )
    ctx.service_warm_choice_present = choice.present
    ctx.service_warm_after_cleanup = choice.checked
    ctx.service_warm_choice_editable = choice.editable
    ctx.service_warm_choice_locked = choice.locked
    ctx.service_warm_choice_locked_reason = choice.locked_reason
end

local function warm_targets_apply(response: any): ()
    State.warm_targets = response
    State.warm_targets_pending = {}
    warm_targets_publish()
end

function M.warm_targets_load(): ()
    local api = State.api
    if not api then
        return
    end
    local warm_targets_ok, warm_targets_response =
        api:rpc("WarmAfterCleanupTargets")
    if warm_targets_ok and warm_targets_response.WarmAfterCleanupTargets then
        warm_targets_apply(warm_targets_response.WarmAfterCleanupTargets)
    end
end

-- Grava a escolha de um item. Devolve se deu certo (o erro já virou toast).
local function warm_target_choice_set(id: string, warm: boolean): boolean
    local api = State.api
    if not api then
        return false
    end
    local choice_set_ok, choice_set_response = api:rpc_checked {
        WarmAfterCleanupChoiceSet = { id = id, warm = warm },
    }
    if choice_set_ok and choice_set_response.WarmAfterCleanupTargets then
        warm_targets_apply(choice_set_response.WarmAfterCleanupTargets)
        return true
    end
    toast { message = tostring(choice_set_response), kind = "error" }
    return false
end

-- Checkbox de um item na Manutenção: fica pendente até o "Salvar".
function warm_target_toggle(id: string, value: any): ()
    State.warm_targets_pending[id] = Helpers.is_true(value)
    warm_targets_publish()
end

-- Toggle da aba Advanced do serviço: grava na hora (não é campo do spec).
function service_warm_after_cleanup_toggle(value: any): ()
    if ctx.service_warm_choice_editable ~= "true" then
        warm_targets_publish()
        return
    end
    local service_id = ctx.service_id or ""
    if service_id == "" then
        return
    end
    if warm_target_choice_set(service_id, Helpers.is_true(value)) then
        toast {
            message = tostring(i18n.tr("Escolha de aquecimento salva")),
            kind = "success",
        }
    else
        M.warm_targets_load()
    end
end

-- Carregado uma vez na conexão (handlers/connection.luau::load_settings) — não
-- faz parte do snapshot de 2s, é config, não estado que muda sozinho (exceto
-- por `last_run`, atualizado ao vivo por `Event::DockerCleanupCompleted` em
-- stream.luau, sem precisar buscar de novo).
function M.docker_cleanup_load(): ()
    local api = State.api
    if not api then
        return
    end
    M.warm_targets_load()
    local docker_cleanup_config_get_ok, docker_cleanup_config_get_response =
        api:rpc("DockerCleanupConfigGet")
    if
        docker_cleanup_config_get_ok
        and docker_cleanup_config_get_response.DockerCleanupConfig
    then
        docker_cleanup_apply_config(
            docker_cleanup_config_get_response.DockerCleanupConfig.config
        )
        ctx.docker_cleanup_last_run_text =
            format.docker_cleanup_last_run_summary(
                docker_cleanup_config_get_response.DockerCleanupConfig.last_run
            )
    end
end

-- Órfão desde que a aba virou <tabbar>: a barra grava `docker_cleanup_kind`
-- sozinha. function docker_cleanup_kind(k: string): ()
--     ctx.docker_cleanup_kind = k
-- end

-- Órfão desde que o seletor de dia da semana virou um <radiogroup> em
-- home.component.gv: o builtin grava `docker_cleanup_weekday` sozinho, no
-- update dele em Rust, e ninguém mais dispara esta ação. Fica comentado porque
-- volta a ser necessário se algum dia o grupo voltar a ser markup à mão (ex.:
-- para recuperar a fileira de pílulas). function docker_cleanup_weekday(w:
-- string): ()
--     ctx.docker_cleanup_weekday = w
-- end

local function docker_cleanup_build_recurrence(): any
    if ctx.docker_cleanup_kind == "interval" then
        return {
            IntervalHours = math.max(
                1,
                tonumber(ctx.docker_cleanup_hours) or 1
            ),
        }
    end
    -- O caminho de volta do <timeedit>: a chave única vira os dois campos que
    -- Recurrence::Daily/Weekly declaram no daemon.
    local hour, minute = format.hour_minute_split(ctx.docker_cleanup_time)
    if ctx.docker_cleanup_kind == "weekly" then
        return {
            Weekly = {
                weekday = tonumber(ctx.docker_cleanup_weekday) or 0,
                hour = hour,
                minute = minute,
            },
        }
    end
    return {
        Daily = {
            hour = hour,
            minute = minute,
        },
    }
end

-- Horas de retenção do formulário → inteiro >= 0; vazio ou inválido volta ao
-- padrão (168 = uma semana).
local function docker_cleanup_retention_hours(value: string): number
    local hours = tonumber(value)
    if hours == nil then
        return 168
    end
    return math.max(0, math.floor(hours))
end

function docker_cleanup_save(): ()
    local api = State.api
    if not api then
        return
    end
    ctx.docker_cleanup_message = i18n.tr("salvando…")
    local cache_hours = docker_cleanup_retention_hours(
        ctx.docker_cleanup_build_cache_older_than_hours
    )
    local images_hours = docker_cleanup_retention_hours(
        ctx.docker_cleanup_images_older_than_hours
    )
    local docker_cleanup_config_set_ok, docker_cleanup_config_set_response =
        api:rpc_checked {
            DockerCleanupConfigSet = {
                config = {
                    enabled = Helpers.is_true(ctx.docker_cleanup_enabled),
                    recurrence = docker_cleanup_build_recurrence(),
                    containers = Helpers.is_true(
                        ctx.docker_cleanup_containers
                    ),
                    images = Helpers.is_true(ctx.docker_cleanup_images),
                    images_all = Helpers.is_true(
                        ctx.docker_cleanup_images_all
                    ),
                    volumes = Helpers.is_true(ctx.docker_cleanup_volumes),
                    volumes_all = Helpers.is_true(
                        ctx.docker_cleanup_volumes_all
                    ),
                    networks = Helpers.is_true(ctx.docker_cleanup_networks),
                    build_cache = Helpers.is_true(
                        ctx.docker_cleanup_build_cache
                    ),
                    build_cache_older_than_hours = cache_hours,
                    images_older_than_hours = images_hours,
                    warm_after_cleanup = not Helpers.is_false(
                        ctx.docker_cleanup_warm_after
                    ),
                    last_run_at = State.docker_cleanup_last_run_at_raw,
                },
            },
        }
    if
        docker_cleanup_config_set_ok
        and docker_cleanup_config_set_response.DockerCleanupConfig
    then
        -- As escolhas da lista têm comando próprio: manda só as que mudaram.
        local saved: { [string]: boolean } = {}
        for _, target in ipairs(State.warm_targets and State.warm_targets.targets or {}) do
            saved[target.id] = target.warm == true
        end
        for id, warm in pairs(State.warm_targets_pending) do
            if saved[id] ~= warm and not warm_target_choice_set(id, warm) then
                break
            end
        end
        M.warm_targets_load()
        docker_cleanup_apply_config(
            docker_cleanup_config_set_response.DockerCleanupConfig.config
        )
        ctx.docker_cleanup_last_run_text =
            format.docker_cleanup_last_run_summary(
                docker_cleanup_config_set_response.DockerCleanupConfig.last_run
            )
        ctx.docker_cleanup_message = i18n.tr("configurações salvas")
        toast {
            message = tostring(i18n.tr("Limpeza automática salva")),
            kind = "success",
        }
    else
        ctx.docker_cleanup_message = i18n.tr("erro: ")
            .. tostring(docker_cleanup_config_set_response)
        toast {
            message = tostring(docker_cleanup_config_set_response),
            kind = "error",
        }
    end
end

-- Botão "Executar agora": roda os recursos marcados fora do horário agendado,
-- independente do interruptor geral (é um botão de teste). Roda em background
-- no daemon — `ctx.docker_cleanup_running` volta a "false" quando
-- `Event::DockerCleanupCompleted` chega (stream.luau::apply_bus_event), não
-- pela resposta deste RPC.
function docker_cleanup_run_now(): ()
    local api = State.api
    if not api then
        return
    end
    local any_selected = Helpers.is_true(ctx.docker_cleanup_containers)
        or Helpers.is_true(ctx.docker_cleanup_images)
        or Helpers.is_true(ctx.docker_cleanup_volumes)
        or Helpers.is_true(ctx.docker_cleanup_networks)
        or Helpers.is_true(ctx.docker_cleanup_build_cache)
    if not any_selected then
        ctx.docker_cleanup_message = i18n.tr("marque pelo menos um recurso")
        return
    end
    local confirmed = confirm {
        title = i18n.tr("Executar limpeza agora?"),
        message = i18n.tr(
            "Roda a limpeza dos recursos marcados imediatamente, fora do "
                .. "horário agendado. Ação irreversível."
        ),
        confirm_label = i18n.tr("Executar"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    ctx.docker_cleanup_running = "true"
    ctx.docker_cleanup_message = i18n.tr("executando…")
    local docker_cleanup_run_now_ok, docker_cleanup_run_now_response =
        api:rpc_checked("DockerCleanupRunNow")
    if not docker_cleanup_run_now_ok then
        ctx.docker_cleanup_running = "false"
        ctx.docker_cleanup_message = i18n.tr("erro: ")
            .. tostring(docker_cleanup_run_now_response)
        toast {
            message = tostring(docker_cleanup_run_now_response),
            kind = "error",
        }
    end
end

-- ── Settings → Atualizações ──────────────────────────────────────────────

-- Pergunta ao daemon se há release mais nova (Command::CheckUpdate: só
-- leitura, com cache de horas no daemon por causa do limite de 60 req/h do
-- GitHub). `force` ignora o cache — o daemon ainda espaça consultas forçadas
-- em ~1 min. Chamada sem `force` na conexão (handlers/connection.luau), para a
-- aba já abrir preenchida; o botão chama com `force`.
function M.update_check(force: boolean): ()
    local api = State.api
    if not api then
        return
    end
    ctx.update_message = i18n.tr("verificando…")
    local update_check_ok, update_check_response =
        api:rpc_checked { CheckUpdate = { force = force } }
    if not update_check_ok then
        -- Sem GitHub, limite de consultas, `enabled = false`: o texto do
        -- daemon já diz a causa. Mantém a última resposta boa na tela.
        ctx.update_message = tostring(update_check_response)
        return
    end
    local update_info = update_check_response.UpdateInfo
    if not update_info then
        ctx.update_message = i18n.tr("resposta inesperada do daemon")
        return
    end
    Stream.apply_update_info(update_info)
    M.update_load_progress()
end

function update_check_now(): ()
    M.update_check(true)
    M.update_app_check()
end

-- ── Atualizar o APP (esta janela), não o daemon ─────────────────────────────

local APP_RELEASE_URL =
    "https://api.github.com/repos/antoniofernandodj/rustploy/releases/latest"

local APP_MANUAL_COMMAND_LINUX = "curl -fsSL "
    .. "https://raw.githubusercontent.com/"
    .. "antoniofernandodj/rustploy/main/install.sh "
    .. "| sudo sh -s -- gui"
local APP_MANUAL_COMMAND_WINDOWS = "irm "
    .. "https://raw.githubusercontent.com/"
    .. "antoniofernandodj/rustploy/main/install.ps1 "
    .. "| iex"
local APP_APPLY_HINT_DEB = i18n.tr(
    "O app baixa a versão nova, pede a senha de administrador do sistema e a "
        .. "instala; só um pacote assinado pelo projeto é aceito. Depois ele "
        .. "reabre sozinho."
)
local APP_APPLY_HINT_ZIP = i18n.tr(
    "O app baixa a versão nova e confere a assinatura; depois fecha, troca os "
        .. "arquivos e reabre sozinho. Só um pacote assinado pelo projeto é "
        .. "aceito."
)

-- Pergunta ao GitHub se há versão nova do app. Ao contrário do daemon, a
-- consulta é daqui (o app roda na máquina da pessoa); a comparação de versões
-- e a escolha do pacote são da ponte nativa `app_update`, para existirem num
-- lugar só (update-core). Em testes o global `app_update` não existe e nada
-- acontece.
function M.update_app_check(): ()
    local native = app_update
    if not native then
        return
    end
    local info = native.info()
    ctx.update_app_current_version = info.version
    ctx.update_app_running = ctx.update_app_running or "false"
    ctx.update_app_percent = ctx.update_app_percent or 0
    ctx.update_app_can_update = info.can_update and "true" or "false"
    ctx.update_app_install_kind = info.install_kind
    ctx.update_app_manual_command = info.os == "windows"
            and APP_MANUAL_COMMAND_WINDOWS
        or APP_MANUAL_COMMAND_LINUX
    ctx.update_app_apply_hint = info.install_kind == "zip"
            and APP_APPLY_HINT_ZIP
        or APP_APPLY_HINT_DEB

    -- Windows: a troca acontece com esta janela fechada; o helper deixa o
    -- resultado para cá.
    local last_ok, last_message = native.last_result()
    if last_message then
        toast {
            message = tostring(last_message),
            kind = last_ok and "success" or "error",
        }
    end

    local http_response = fetch(APP_RELEASE_URL, {
        headers = {
            ["User-Agent"] = "rustploy-gui/" .. info.version,
            ["Accept"] = "application/vnd.github+json",
        },
        timeout = 15000,
    })
    if not http_response.ok then
        ctx.update_app_message = i18n.tr("Não consegui consultar o GitHub: ")
            .. tostring(
                http_response.error ~= "" and http_response.error
                    or http_response.status
            )
        return
    end
    local plan, plan_error = native.plan(http_response.body)
    if not plan then
        ctx.update_app_message = tostring(plan_error)
        return
    end
    ctx.update_app_latest_version = plan.latest_version
    ctx.update_app_release_url = plan.html_url
    ctx.update_app_is_available = plan.is_update_available and "true"
        or "false"
    ctx.update_app_deb_url = plan.deb_url or ""
    ctx.update_app_deb_name = plan.deb_name or ""
    ctx.update_app_signature_url = plan.signature_url or ""
    ctx.update_app_message = plan.is_update_available
            and (i18n.tr("Há uma versão nova do app: ") .. plan.latest_version)
        or i18n.tr("O app está na versão mais recente.")
end

-- Acompanha a instalação que o Rust faz numa thread
-- (`app_update.install_start`): atualiza a barra e a mensagem a cada 250 ms e,
-- no fim, reabre o app (ou mostra a causa da falha).
local function update_app_poll(is_zip: boolean): ()
    local native = app_update
    if not native then
        return
    end
    local status = native.install_status()
    if status.running then
        ctx.update_app_percent = status.percent or 0
        ctx.update_app_message = if status.percent
            then `{status.phase}… {math.floor(status.percent)}%`
            else `{status.phase}…`
        after(250, function(): ()
            update_app_poll(is_zip)
        end)
        return
    end

    ctx.update_app_running = "false"
    if not status.ok then
        ctx.update_app_message = i18n.tr("A atualização do app falhou: ")
            .. tostring(status.message)
        toast { message = tostring(status.message), kind = "error" }
        return
    end
    ctx.update_app_message = is_zip
            and i18n.tr("Conferido. Fechando para trocar os arquivos…")
        or i18n.tr("Atualizado. Reabrindo o app…")
    local restart_error = native.restart()
    if restart_error then
        ctx.update_app_message = is_zip
                and (i18n.tr("Nada foi trocado: ") .. tostring(restart_error))
            or (
                i18n.tr("Atualizado, mas não consegui reabrir: ")
                .. tostring(restart_error)
                .. i18n.tr(". Abra o Rustploy de novo.")
            )
    end
end

-- Cancela o download em andamento (depois dele, a senha e a instalação não se
-- cancelam).
function update_app_cancel(): ()
    if app_update then
        app_update.install_cancel()
    end
end

-- Baixa o pacote, pede a senha (pkexec) e instala; ao fim reabre o app. Tudo
-- roda numa thread do app: a janela continua respondendo e a barra mostra o
-- download.
function update_app_apply(): ()
    local native = app_update
    if not native or ctx.update_app_deb_url == "" then
        return
    end
    local is_zip = ctx.update_app_install_kind == "zip"
    local confirmed = confirm {
        title = i18n.tr("Atualizar o app?"),
        message = i18n.tr("O app baixa a versão ")
            .. ctx.update_app_latest_version
            .. (is_zip and i18n.tr(
                ", confere a assinatura e fecha para trocar os arquivos; "
                    .. "depois reabre. "
            ) or i18n.tr(
                ", pede a senha de administrador e a instala; depois reabre. "
            ))
            .. i18n.tr("Só um pacote assinado pelo projeto é instalado."),
        confirm_label = i18n.tr("Atualizar"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    ctx.update_app_message = i18n.tr("atualizando…")
    ctx.update_app_percent = 0
    local started, start_error = native.install_start(
        ctx.update_app_deb_url,
        ctx.update_app_signature_url,
        ctx.update_app_deb_name
    )
    if not started then
        ctx.update_app_message = i18n.tr("A atualização do app falhou: ")
            .. tostring(start_error)
        toast { message = tostring(start_error), kind = "error" }
        return
    end
    ctx.update_app_running = "true"
    update_app_poll(is_zip)
end

-- Texto do que o daemon sabe sobre a atualização em curso ou a última
-- tentativa (Command::UpdateStatus). Existe porque a GUI não vê o fim: o dpkg
-- reinicia o daemon no meio, o stream cai e esta janela volta ao login. Ao
-- reconectar, `update_check` chama isto e a pessoa descobre se deu certo e, se
-- não, por quê.
local function update_progress_text(update_progress: any): string
    local stage = update_progress.stage
    local target = update_progress.target_version
    local message = update_progress.message or ""
    if stage == "Downloading" then
        return i18n.tr("Atualizando… ") .. message
    elseif stage == "Installing" then
        return i18n.tr("Instalando")
            .. (target and (" " .. target) or "")
            .. i18n.tr(
                "… o daemon vai reiniciar e esta janela volta ao login."
            )
    elseif stage == "RollingBack" then
        return i18n.tr(
            "Revertendo… o daemon vai reiniciar e esta janela volta ao login."
        )
    elseif stage == "Succeeded" then
        return i18n.tr("Atualizado")
            .. (target and (i18n.tr(" para ") .. target) or "")
            .. "."
    elseif stage == "Failed" then
        return i18n.tr("A atualização falhou: ") .. message
    elseif stage == "RolledBack" then
        return i18n.tr("A atualização foi revertida: ") .. message
    end
    return ""
end

function M.update_load_progress(): ()
    local api = State.api
    if not api then
        return
    end
    local update_status_ok, update_status_response = api:rpc("UpdateStatus")
    local update_progress = update_status_ok
            and update_status_response.UpdateProgress
        or nil
    if not update_progress then
        return
    end
    ctx.update_is_helper_available = update_progress.is_helper_available
            and "true"
        or "false"
    ctx.update_progress_message = update_progress_text(update_progress)
end

-- Atualiza o daemon pelo app (Command::ApplyUpdate). A confirmação diz o que
-- vai acontecer; se há deploy em andamento o daemon recusa e a pessoa decide
-- de novo.
function update_apply(): ()
    local api = State.api
    if not api then
        return
    end
    local confirmed = confirm {
        title = i18n.tr("Atualizar o daemon?"),
        message = i18n.tr("O daemon baixa a versão ")
            .. ctx.update_latest_version
            .. i18n.tr(
                ", confere a assinatura e a instala. Ele reinicia (os "
                    .. "containers dos serviços continuam rodando) e esta "
                    .. "janela volta ao login. Um snapshot do banco é "
                    .. "guardado antes."
            ),
        confirm_label = i18n.tr("Atualizar"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    ctx.update_progress_message = i18n.tr("pedindo a atualização…")
    local apply_ok, apply_response =
        api:rpc_checked { ApplyUpdate = { allow_active_deploys = false } }
    if
        not apply_ok
        and string.find(tostring(apply_response), "DeploysInProgress", 1, true)
    then
        local confirmed_anyway = confirm {
            title = i18n.tr("Há deploy em andamento"),
            message = i18n.tr(
                "Atualizar agora interrompe o deploy que está rodando ou na "
                    .. "fila. Atualizar mesmo assim?"
            ),
            confirm_label = i18n.tr("Atualizar mesmo assim"),
            destructive = true,
        }
        if not confirmed_anyway then
            ctx.update_progress_message = ""
            return
        end
        apply_ok, apply_response =
            api:rpc_checked { ApplyUpdate = { allow_active_deploys = true } }
    end
    if not apply_ok then
        ctx.update_progress_message = tostring(apply_response)
        toast { message = tostring(apply_response), kind = "error" }
        return
    end
    ctx.update_progress_message = i18n.tr(
        "Atualizando… o daemon vai reiniciar e esta janela volta ao login. "
            .. "Entre de novo em cerca de um minuto."
    )
    State.restart_notice = i18n.tr("Atualizando o daemon para a ")
        .. ctx.update_latest_version
        .. i18n.tr(
            ": ele reiniciou e você voltou ao login. Entre de novo em cerca "
                .. "de um minuto."
        )
    toast { message = i18n.tr("Atualização iniciada"), kind = "success" }
end

-- Volta os binários para os do backup da última atualização
-- (Command::UpdateRollback).
function update_rollback(): ()
    local api = State.api
    if not api then
        return
    end
    local confirmed = confirm {
        title = i18n.tr("Reverter para a versão anterior?"),
        message = i18n.tr(
            "Restaura os binários do backup da última atualização e reinicia "
                .. "o daemon. O banco não é revertido: se a versão nova "
                .. "migrou o esquema, o snapshot guardado antes da "
                .. "atualização fica no diretório do banco."
        ),
        confirm_label = i18n.tr("Reverter"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    ctx.update_progress_message = i18n.tr("revertendo…")
    local rollback_ok, rollback_response = api:rpc_checked("UpdateRollback")
    if not rollback_ok then
        ctx.update_progress_message = tostring(rollback_response)
        toast { message = tostring(rollback_response), kind = "error" }
        return
    end
    ctx.update_progress_message = i18n.tr(
        "Revertendo… o daemon vai reiniciar e esta janela volta ao login. "
            .. "Entre de novo em cerca de um minuto."
    )
    State.restart_notice = i18n.tr(
        "Revertendo o daemon para a versão anterior: ele reiniciou e você "
            .. "voltou ao login. Entre de novo em cerca de um minuto."
    )
    toast { message = i18n.tr("Reversão iniciada"), kind = "success" }
end

-- Item do menu vertical de Settings (home/settings.component.gv): abre a
-- seção.
function settings_tab_pick(id: string): ()
    ctx.settings_tab = id
end

return M
