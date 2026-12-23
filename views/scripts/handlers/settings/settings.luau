--!strict
--!nolint FunctionUnused
-- handlers/settings/settings.luau — Settings (Web Server) e Settings → Git
-- (provedores Gitea: conectar via OAuth/PAT, atualizar lista, remover).

local Stores = require("../../infra/screen_stores")
local UpdatesShared = Stores.updates_shared
local Updates = Stores.updates
local State = require("../../infra/state")
local RuntimeCleanup = require("../../domain/runtime_cleanup")
local format = require("../../presentation/format")
local Stream = require("../shell/stream")

local M = {}

-- ── Settings (Web Server) ────────────────────────────────────────────────

function M.git_provider_refresh_list(): ()
    local api = State.api
    if not api then
        return
    end
    local git_provider_list_ok, git_provider_list_response =
        api:rpc("GitProviderList")
    if git_provider_list_ok and git_provider_list_response.GitProviders then
        Stores.gitsync_form_shared.set(
            "gitea_providers",
            format.git_providers(git_provider_list_response.GitProviders)
        )
        Stores.settings.set {
            gitea_count = #git_provider_list_response.GitProviders,
        }
    end
end

-- Exposta para o nav: abrir Settings carrega a lista sem depender da aba Git.
M.git_provider_refresh_list = M.git_provider_refresh_list

-- ── Settings → Sincronização → Baixar a infra ────────────────────────────
--
-- O daemon devolve os MESMOS arquivos que o `state_git` grava no repositório
-- (`InfraFiles`: settings.yml, providers.yml, projects/<id>/project.yml…), com
-- os secrets como ENC[age:…]. Aqui só viram um `.zip` (`zip_write` do motor,
-- glacier-ui 0.123+) no caminho escolhido no diálogo nativo do SO. Não há
-- importar: restaurar é pôr a árvore num repositório e sincronizar.

-- ── Settings → Manutenção (limpeza automática de Docker) ─────────────────
-- Ver docs/arquivo/plano-limpeza-automatica-docker.md. Config é um singleton
-- do daemon (não uma lista) — sem tabela própria, carregada/salva inteira a
-- cada Get/Set. `runtime_cleanup_last_run_at_raw`/`dc_next_run_at_raw` são
-- campos "mudos" (não exibidos, só round-trip): preservam o `last_run_at` real
-- entre saves pra um agendamento `IntervalHours` não reiniciar a contagem toda
-- vez que o usuário aperta "Save" sem ter mudado nada de agendamento.

-- A config gravada vira o formulário da aba (JSON, para a prop `saved` do
-- ViewModel de Manutenção — views/home/settings/maintenance.vm.luau) e o
-- rótulo da próxima execução.
function M.runtime_cleanup_apply_config(config: any): ()
    Stores.settings.set {
        runtime_cleanup_form = json.encode(RuntimeCleanup.form(config)),
    }
    Stores.maintenance.set {
        runtime_cleanup_next_run_label = config.next_run_at
                and format.date_day_month_hour_minute(config.next_run_at)
            or "—",
    }
    State.runtime_cleanup_last_run_at_raw = config.last_run_at
end

-- ── Lista "aquecer depois da limpeza" (Command::WarmAfterCleanupTargets) ──
-- O daemon decide o padrão de cada item; aqui só exibe e manda a escolha.

-- Republica nos stores tudo que lê `State.warm_targets`: a lista da Manutenção
-- e o toggle da aba Advanced do serviço aberto.
function M.warm_targets_publish(): ()
    local response = State.warm_targets
    local targets = response and response.targets or {}
    local rows = format.runtime_cleanup_warm_target_rows(
        targets,
        State.warm_targets_pending
    )
    -- O checkbox lê o caminho do próprio campo `checked` dentro da lista do
    -- store (o motor desce no JSON; índice a partir de 0). Clicar não grava
    -- ali: o `on_toggle` guarda a escolha pendente e republica a lista.
    for position, row in ipairs(rows) do
        if row.kind == "item" then
            row.bind_checked = "store.maintenance.warm_targets."
                .. tostring(position - 1)
                .. ".checked"
        end
    end
    Stores.maintenance.set("warm_targets", format.encode_array(rows))
    Stores.maintenance.set {
        warm_targets_empty = (#targets == 0) and true or false,
    }
    local choice = format.runtime_cleanup_service_warm_choice(
        response,
        State.loaded_service_id
    )
    Stores.advanced.set("service_warm_choice_present", choice.present)
    Stores.advanced.set("service_warm_after_cleanup", choice.checked)
    State.session.service_warm_choice_editable = choice.editable
    Stores.advanced.set("service_warm_choice_locked", choice.locked)
    Stores.advanced.set(
        "service_warm_choice_locked_reason",
        choice.locked_reason
    )
end

local function warm_targets_apply(response: any): ()
    State.warm_targets = response
    State.warm_targets_pending = {}
    M.warm_targets_publish()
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
function M.warm_target_choice_set(id: string, warm: boolean): boolean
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

-- Carregado uma vez na conexão (handlers/shell/connection.luau::load_settings)
-- — não faz parte do snapshot de 2s, é config, não estado que muda sozinho
-- (exceto por `last_run`, atualizado ao vivo por
-- `Event::RuntimeCleanupCompleted` em stream.luau, sem precisar buscar de
-- novo).
function M.runtime_cleanup_load(): ()
    local api = State.api
    if not api then
        return
    end
    M.warm_targets_load()
    local runtime_cleanup_config_get_ok, runtime_cleanup_config_get_response =
        api:rpc("RuntimeCleanupConfigGet")
    if
        runtime_cleanup_config_get_ok
        and runtime_cleanup_config_get_response.RuntimeCleanupConfig
    then
        local cleanup =
            runtime_cleanup_config_get_response.RuntimeCleanupConfig
        M.runtime_cleanup_apply_config(cleanup.config)
        Stores.maintenance.set(
            "runtime_cleanup_last_run_text",
            format.runtime_cleanup_last_run_summary(cleanup.last_run)
        )
    end
end

-- ── Settings → Atualizações ──────────────────────────────────────────────

-- Pergunta ao daemon se há release mais nova (Command::CheckUpdate: só
-- leitura, com cache de horas no daemon por causa do limite de 60 req/h do
-- GitHub). `force` ignora o cache — o daemon ainda espaça consultas forçadas
-- em ~1 min. Chamada sem `force` na conexão (handlers/shell/connection.luau),
-- para a aba já abrir preenchida; o botão chama com `force`.
function M.update_check(force: boolean): ()
    local api = State.api
    if not api then
        return
    end
    Updates.set { update_message = i18n.tr("verificando…") }
    local update_check_ok, update_check_response =
        api:rpc_checked { CheckUpdate = { force = force } }
    if not update_check_ok then
        -- Sem GitHub, limite de consultas, `enabled = false`: o texto do
        -- daemon já diz a causa. Mantém a última resposta boa na tela.
        Updates.set { update_message = tostring(update_check_response) }
        return
    end
    local update_info = update_check_response.UpdateInfo
    if not update_info then
        Updates.set {
            update_message = i18n.tr("resposta inesperada do daemon"),
        }
        return
    end
    Stream.apply_update_info(update_info)
    M.update_load_progress()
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
    Updates.set("update_app_current_version", info.version)
    UpdatesShared.set {
        update_app_running = UpdatesShared.update_app_running or false,
    }
    UpdatesShared.set {
        update_app_percent = UpdatesShared.update_app_percent or 0,
    }
    UpdatesShared.set {
        update_app_can_update = info.can_update and true or false,
    }
    State.session.update_app_install_kind = info.install_kind
    UpdatesShared.set(
        "update_app_manual_command",
        info.os == "windows" and APP_MANUAL_COMMAND_WINDOWS
            or APP_MANUAL_COMMAND_LINUX
    )
    Updates.set(
        "update_app_apply_hint",
        info.install_kind == "zip" and APP_APPLY_HINT_ZIP or APP_APPLY_HINT_DEB
    )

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
        UpdatesShared.set {
            update_app_message = i18n.tr("Não consegui consultar o GitHub: ")
                .. tostring(
                    http_response.error ~= "" and http_response.error
                        or http_response.status
                ),
        }
        return
    end
    local plan, plan_error = native.plan(http_response.body)
    if not plan then
        UpdatesShared.set { update_app_message = tostring(plan_error) }
        return
    end
    UpdatesShared.set("update_app_latest_version", plan.latest_version)
    State.session.update_app_release_url = plan.html_url
    UpdatesShared.set {
        update_app_is_available = plan.is_update_available and true or false,
    }
    State.session.update_app_deb_url = plan.deb_url or ""
    State.session.update_app_deb_name = plan.deb_name or ""
    State.session.update_app_signature_url = plan.signature_url or ""
    UpdatesShared.set {
        update_app_message = if plan.is_update_available
            then i18n.tr("Há uma versão nova do app: ") .. plan.latest_version
            else i18n.tr("O app está na versão mais recente."),
    }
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
        UpdatesShared.set { update_app_percent = status.percent or 0 }
        UpdatesShared.set(
            "update_app_message",
            if status.percent
                then `{status.phase}… {math.floor(status.percent)}%`
                else `{status.phase}…`
        )
        after(250, function(): ()
            update_app_poll(is_zip)
        end)
        return
    end

    UpdatesShared.set { update_app_running = false }
    if not status.ok then
        UpdatesShared.set {
            update_app_message = i18n.tr("A atualização do app falhou: ")
                .. tostring(status.message),
        }
        toast { message = tostring(status.message), kind = "error" }
        return
    end
    UpdatesShared.set {
        update_app_message = is_zip and i18n.tr(
            "Conferido. Fechando para trocar os arquivos…"
        ) or i18n.tr("Atualizado. Reabrindo o app…"),
    }
    local restart_error = native.restart()
    if restart_error then
        UpdatesShared.set(
            "update_app_message",
            is_zip
                    and (i18n.tr("Nada foi trocado: ") .. tostring(
                        restart_error
                    ))
                or (
                    i18n.tr("Atualizado, mas não consegui reabrir: ")
                    .. tostring(restart_error)
                    .. i18n.tr(". Abra o Rustploy de novo.")
                )
        )
    end
end

-- Cancela o download em andamento (depois dele, a senha e a instalação não se
-- cancelam).
function M.update_app_cancel(): ()
    if app_update then
        app_update.install_cancel()
    end
end

-- Baixa o pacote, pede a senha (pkexec) e instala; ao fim reabre o app. Tudo
-- roda numa thread do app: a janela continua respondendo e a barra mostra o
-- download.
function M.update_app_apply(): ()
    local native = app_update
    if not native or State.session.update_app_deb_url == "" then
        return
    end
    local is_zip = State.session.update_app_install_kind == "zip"
    local confirmed = confirm {
        title = i18n.tr("Atualizar o app?"),
        message = i18n.tr("O app baixa a versão ")
            .. UpdatesShared.update_app_latest_version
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
    UpdatesShared.set {
        update_app_message = i18n.tr("atualizando…"),
        update_app_percent = 0,
    }
    local started, start_error = native.install_start(
        State.session.update_app_deb_url,
        State.session.update_app_signature_url,
        State.session.update_app_deb_name
    )
    if not started then
        UpdatesShared.set {
            update_app_message = i18n.tr("A atualização do app falhou: ")
                .. tostring(start_error),
        }
        toast { message = tostring(start_error), kind = "error" }
        return
    end
    UpdatesShared.set { update_app_running = true }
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
            .. i18n.tr("… o daemon vai reiniciar e o app reconecta sozinho.")
    elseif stage == "RollingBack" then
        return i18n.tr(
            "Revertendo… o daemon vai reiniciar e o app reconecta sozinho."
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

--- Mostra o ponto em que a atualização está e o devolve (nil: sem resposta).
function M.update_load_progress(): string?
    local api = State.api
    if not api then
        return nil
    end
    local update_status_ok, update_status_response = api:rpc("UpdateStatus")
    local update_progress = update_status_ok
            and update_status_response.UpdateProgress
        or nil
    if not update_progress then
        return nil
    end
    Updates.set {
        update_is_helper_available = update_progress.is_helper_available
                and true
            or false,
    }
    Updates.set(
        "update_progress_message",
        update_progress_text(update_progress)
    )
    return update_progress.stage
end

return M
