--!strict
--!nolint FunctionUnused
-- handlers/shell/connection.luau — ciclo de vida da sessão: init (semeia o
-- contexto), login/logout, configurações do daemon buscadas uma vez na
-- conexão.

local Stores = require("../../infra/screen_stores")
local SelectionProject = Stores.selection_project
local SelectionService = Stores.selection_service
local WebStore = Stores.web
local State = require("../../infra/state")
local Helpers = require("../../support/helpers")
local Api = require("../../infra/net/api")
local format = require("../../presentation/format")
local Stream = require("stream")
local Settings = require("../settings/settings")
local AccessKey = require("../../domain/access_key")
local SavedServers = require("../../domain/saved_servers")
local History = require("history")
local Language = require("../settings/language")

-- O login lembrado (lista de servidor/token no `storage`) é o Model
-- domain/saved_servers.luau; o estado da tela (token digitado, servidor
-- escolhido, "conecta em…", erro do campo) é do ViewModel do login.
local M = {}

-- ── init: semeia o contexto para a UI pintar antes de qualquer dado ─────────
function init(): ()
    Language.restore()
    if Stores.login.status_line == "" then
        Stores.login.set { status_line = i18n.tr("pronto para conectar") }
    end
    -- Sidebar-gaveta (<drawer> em shell.component.gv): começa aberta; o ☰ da
    -- topbar alterna via `drawer::toggle:menu`. O widget e o retrato do
    -- "voltar" (history.luau) leem a chave crua: o padrão do store tem de
    -- estar gravado.
    Stores.shell.set("menu", Stores.shell.menu)
    Stores.navigation.set("view", Stores.navigation.view)
    Stores.navigation.set("tab", Stores.navigation.tab)
    Stores.general.set("provider_tab", Stores.general.provider_tab)
    Stores.runtime_shared.set("runtime_tab", Stores.runtime_shared.runtime_tab)
    Stores.ingress.set("ingress_tab", Stores.ingress.ingress_tab)
    Stores.deploy_engine.set(
        "deploy_engine_tab",
        Stores.deploy_engine.deploy_engine_tab
    )
    Stores.project_services.set(
        "project_tab",
        Stores.project_services.project_tab
    )
    -- O spec do serviço vai por prop às abas, que o decodificam: tem de nascer
    -- "{}".
    Stores.shell.set("service_spec", Stores.shell.service_spec)
    -- Checkboxes do Infra as Code (Settings → aba IaC): semeados aqui pra o
    -- estado ser determinístico e o `do_import` nunca ler `nil`. Coleção fixa
    -- do <radiogroup> de dia da semana (aba Manutenção). Semeada aqui, e não
    -- no runtime_cleanup_apply_config, porque não depende da config carregada:
    -- se o load falhasse, a lista sumiria e o grupo ficaria vazio.
    Stores.job_form_shared.set("weekdays", format.weekdays())
    -- Aba Sincronização (estado de infra ↔ git). Os valores reais vêm no
    -- snapshot (handlers/shell/stream.luau); aqui só o formulário e os
    -- defaults, para o markup nunca ler `nil`. Ver presentation/state_git.luau
    -- e handlers/settings/state_git.luau. Aba Dados → Backup no S3: a lista
    -- nasce vazia (o markup nunca lê `nil`);
    -- handlers/services/service_backup.luau. Aba "Bancos compartilhados" do
    -- projeto (handlers/projects/project_databases.luau).
    require("../projects/project_databases").seed()
    SelectionProject.set {
        selected_project_id = SelectionProject.selected_project_id or "",
    }
    SelectionService.set {
        selected_service = SelectionService.selected_service or "",
    }
    -- Lista "aquecer depois da limpeza" e o toggle do serviço
    -- (handlers/settings/settings.luau::warm_targets_publish).
    -- Aba Atualizações (Command::CheckUpdate). Semeadas aqui para o markup
    -- nunca ler `nil`; `update_check` as preenche.
    -- Atualização do APP (esta janela), ver
    -- handlers/settings/settings.luau::update_app_check.
    Stores.updates_shared.set(
        "update_app_manual_command",
        (
            "curl -fsSL https://raw.githubusercontent.com/"
            .. "antoniofernandodj/rustploy/main/install.sh | sudo sh -s -- gui"
        )
    )
    if Stores.updates.update_app_apply_hint == "" then
        Stores.updates.set {
            update_app_apply_hint = i18n.tr(
                "O app baixa a versão nova, pede a senha de administrador do "
                    .. "sistema e a instala; só um pacote assinado pelo projeto é "
                    .. "aceito. Depois ele reabre sozinho."
            ),
        }
    end
    Stores.updates.set {
        update_install_command = "curl -fsSL "
            .. "https://raw.githubusercontent.com/"
            .. "antoniofernandodj/rustploy/main/install.sh "
            .. "| sudo sh",
    }
    -- Editor de rota própria (tela Ingress) nasce fechado.
    -- Tela Volumes e o "usar volume existente" do Compose nascem fechados.
    -- Token de conexão do servidor mais usado por último (topo da lista): o
    -- login nasce pronto para conectar de novo sem escolher nada. Um valor já
    -- no contexto (teste, ou um login anterior) não é pisado.
    if Stores.login.access_key == "" then
        Stores.login.set("access_key", SavedServers.latest_key())
    end
end

-- Configurações do daemon + provedores Git, buscados uma vez na conexão (não
-- entram no snapshot para não sobrescrever campos que o usuário edita).
local function load_settings(): ()
    local api = State.api
    if not api then
        return
    end
    State.saved_daemon_settings = nil
    local get_daemon_settings_ok, get_daemon_settings_response =
        api:rpc("GetDaemonSettings")
    if
        get_daemon_settings_ok and get_daemon_settings_response.DaemonSettings
    then
        -- Base pública derivada pelo daemon a partir de [api] domain/port — é
        -- só-leitura (não há setter no protocolo), serve para exibir a base do
        -- webhook e montar a redirect URI do OAuth.
        local daemon_settings = get_daemon_settings_response.DaemonSettings
        local base = daemon_settings.public_base_url or ""
        Stores.settings_shared.set("server_settings_public_base", base)
        WebStore.set { server_settings_email = daemon_settings.acme_email or "" }
        local registry_domain = daemon_settings.registry_domain or ""
        WebStore.set("server_settings_registry_domain", registry_domain)
        State.saved_daemon_settings = {
            email = daemon_settings.acme_email or "",
            registry_domain = daemon_settings.registry_domain or "",
        }
    end
    -- O token de conexão deste servidor, para Settings → Web Server → copiar.
    -- Montado aqui (já temos url + token da sessão) em vez de pedida ao
    -- daemon: assim ele é o que FUNCIONOU desta máquina, não o do
    -- `public_base_url`.
    State.session.server_access_key = if api.token
        then AccessKey.encode(api.base_url, api.token)
        else ""
    -- O comando que liga o Claude Code ao MCP deste servidor, pronto para
    -- colar num terminal: o token já resolvido, sem `curl /api/login` no meio.
    WebStore.set {
        server_mcp_command = "claude mcp add --transport http --scope "
            .. "user "
            .. "rustploy "
            .. api.base_url
            .. "/mcp"
            .. (
                if api.token
                    then ' --header "Authorization: Bearer ' .. api.token .. '"'
                    else ""
            ),
    }
    -- Codex lê MCP HTTP do ~/.codex/config.toml: o cabeçalho vai num bloco
    -- TOML.
    WebStore.set {
        server_mcp_command_codex = '[mcp_servers.rustploy]\nurl = "'
            .. api.base_url
            .. '/mcp"'
            .. (
                if api.token
                    then '\nhttp_headers = { Authorization = "Bearer '
                        .. api.token
                        .. '" }'
                    else ""
            ),
    }
    WebStore.set {
        server_mcp_command_gemini = "gemini mcp add --transport http "
            .. "--scope "
            .. "user "
            .. (if api.token
                then '--header "Authorization: Bearer ' .. api.token .. '" '
                else "")
            .. "rustploy "
            .. api.base_url
            .. "/mcp",
    }
    WebStore.set(
        "server_access_key_short",
        if api.token
            then string.sub(State.session.server_access_key, 1, 12)
                .. "…"
                .. string.sub(State.session.server_access_key, -6)
            else i18n.tr("— (daemon sem token)")
    )
    local git_provider_list_ok, git_provider_list_response =
        api:rpc("GitProviderList")
    if git_provider_list_ok and git_provider_list_response.GitProviders then
        Stores.settings.set {
            gitea_count = #git_provider_list_response.GitProviders,
        }
    end
    Settings.runtime_cleanup_load()
end

-- O esquema de um `host:porta`: o token de conexão não o carrega. Sonda `GET
-- /api/version` (pública, sem token) primeiro com o esquema de um servidor já
-- salvo com esse endereço, depois https, depois http — qualquer resposta HTTP,
-- até um 404, prova que o esquema é aquele; erro de transporte (TLS recusado,
-- conexão fechada) passa para o próximo.
local function resolve_base(address: string): (string?, string?)
    local schemes: { string } = {}
    local saved_scheme = SavedServers.scheme_for(address)
    if saved_scheme then
        table.insert(schemes, saved_scheme)
    end
    for _, scheme in ipairs({ "https", "http" }) do
        if not table.find(schemes, scheme) then
            table.insert(schemes, scheme)
        end
    end
    local last_error = ""
    for _, scheme in ipairs(schemes) do
        local base = scheme .. "://" .. address
        local http_response = Api.probe(base)
        if http_response.status ~= nil and http_response.status > 0 then
            return base, nil
        end
        last_error = if http_response.error ~= nil
                and http_response.error ~= ""
            then http_response.error
            else i18n.tr("sem resposta")
    end
    return nil,
        i18n.tr("não deu para falar com ") .. address .. i18n.tr(
            " nem por https nem por http ("
        ) .. last_error .. ")"
end

-- on_submit/on_click do formulário de login: decodifica o token de conexão
-- (base64 de `host:porta::token`), descobre o esquema e usa o token da API
-- direto como Bearer — sem `/api/login`, o daemon não precisa de nada novo.
-- Valida a sessão com um DaemonStatus antes de abrir o stream. `fetch`
-- suspende a corrotina. Devolve a mensagem de erro do CAMPO do token (que o
-- ViewModel do login mostra sob o campo) quando o token não decodifica; nil
-- quando seguiu adiante (a falha de rede vai para o `error` do store do
-- login).
local function connect(access_key: string): string?
    local decoded_key, key_error = AccessKey.decode(access_key)
    if not decoded_key then
        return key_error or i18n.tr("token de conexão inválido")
    end
    Stores.login.set {
        status_line = i18n.tr("conectando…"),
        error = "",
    }

    local resolved_base, resolve_error = resolve_base(decoded_key.address)
    local base = if resolved_base
        then Helpers.normalize_url(resolved_base)
        else nil
    if not base then
        Stores.login.set(
            "error",
            resolve_error
                or (
                    i18n.tr("endereço inválido no token de conexão: ")
                    .. decoded_key.address
                )
        )
        Stores.login.set { status_line = i18n.tr("falha na conexão") }
        State.session.connected = false
        return nil
    end
    local token = decoded_key.token

    Stores.api.set("api_url", base)
    Stores.credential.set("api_token", token)
    -- Topbar: a qual servidor esta janela está ligada (host:porta, sem
    -- esquema).
    Stores.shell.set(
        "connected_server",
        string.match(base, "^%a[%w+.-]*://(.+)$") or base
    )
    local client = Api.new(base, token)
    State.api = client
    local daemon_status_ok, daemon_status_response = client:rpc("DaemonStatus")
    if not daemon_status_ok then
        State.api = nil
        Stores.login.set("error", daemon_status_response)
        Stores.login.set { status_line = i18n.tr("falha na conexão") }
        State.session.connected = false
        return nil
    end

    -- Só salva na lista quando a conexão realmente deu certo — uma tentativa
    -- com URL/token errados não deve virar entrada salva.
    SavedServers.remember(base, token)

    History.clear()
    State.session.connected = true
    Stores.login.set { status_line = i18n.tr("conectado") }
    Stores.navigation.set { screen = "shell" }

    load_settings()
    Stream.open_stream()
    -- Depois do stream: se o daemon não alcançar o GitHub, a consulta leva até
    -- ~15 s, e o painel ao vivo não pode esperar por isso.
    Settings.update_check(false)
    Settings.update_app_check()
    return nil
end

-- Logout: nada da sessão anterior pode sobreviver em RAM — nem nos stores
-- e no estado dos ViewModels (de onde a UI pinta tudo: nomes de projeto,
-- linhas de log, api_token…) nem no `State` (cache do snapshot/métricas).
--
-- Em vez de enumerar o que limpar — a lista cresce a cada tela nova e sempre
-- esquece alguma — `app_reset()` apaga TODO o estado do app e `init()` semeia
-- os padrões como no boot. O login lembrado volta do `storage` (disco), não
-- da memória, então conectar de novo continua nascendo preenchido.
function M.disconnect(): ()
    if State.state_conn then
        pcall(function()
            State.state_conn:close()
        end)
        State.state_conn = nil
    end
    History.clear()
    State.api = nil
    State.snap = nil
    State.revealed_secrets = {}
    State.last_pairs = {}
    State.metrics_by_id = {}
    State.jobs_by_id = {}
    State.new_service_templates_all = {}
    State.search_term = ""
    State.restart_notice = ""
    State.session = State.new_session()
    State.loaded_service_id = ""
    State.deploy_track =
        { service_id = "", deployment_id = "", running = false, name = "" }

    -- Todo o estado do app volta ao padrão (stores e estado dos ViewModels),
    -- e cada ViewModel roda o `init` de novo ao montar — o do login relê o
    -- token e a lista de servidores salvos. O token lembrado atravessa o
    -- reset: o login volta preenchido com o servidor de onde se saiu.
    local remembered_key = Stores.login.access_key
    app_reset()
    Stores.login.set("access_key", remembered_key)
    init()
    State.session.connected = false
    Stores.navigation.set { screen = "login" }
    Stores.login.set { status_line = i18n.tr("desconectado") }
end

function M.connect_with(token: string): string?
    return connect(token)
end

return M
