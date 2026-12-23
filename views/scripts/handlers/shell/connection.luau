--!strict
--!nolint FunctionUnused
-- handlers/shell/connection.luau — ciclo de vida da sessão: init (semeia o
-- contexto), login e logout.

local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local Helpers = require("../../support/helpers")
local Api = require("../../infra/net/api")
local Stream = require("stream")
local Seeds = require("seeds")
local Settings = require("../settings/settings")
local AccessKey = require("../../domain/access_key")
local SavedServers = require("../../domain/saved_servers")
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
    Seeds.publish()
    -- Token de conexão do servidor mais usado por último (topo da lista): o
    -- login nasce pronto para conectar de novo sem escolher nada. Um valor já
    -- no contexto (teste, ou um login anterior) não é pisado.
    if Stores.login.access_key == "" then
        Stores.login.set("access_key", SavedServers.latest_key())
    end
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
    -- A qual servidor esta janela está ligada (host:porta, sem esquema).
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

    State.session.connected = true
    Stores.login.set { status_line = i18n.tr("conectado") }
    Stores.navigation.set { screen = "shell" }
    require("shell_loader").load()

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
    State.api = nil
    State.snap = nil
    State.revealed_secrets = {}
    State.last_pairs = {}
    State.metrics_by_id = {}
    State.jobs_by_id = {}
    State.new_service_templates_all = {}
    State.search_term = ""
    State.restart_deadline = 0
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
