--!strict
-- handlers/settings/server_settings.luau — o que o mini-app Configurações
-- busca ao abrir: as configurações do daemon, o token de conexão, os comandos
-- do MCP e as contas Git. Cada janela tem a própria memória, então quem mostra
-- é quem busca.

local Stores = require("../../infra/screen_stores")
local WebStore = Stores.web
local State = require("../../infra/state")
local AccessKey = require("../../domain/access_key")
local Settings = require("settings")

local M = {}

function M.load(): ()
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
        WebStore.set {
            server_settings_email = daemon_settings.acme_email or "",
            -- Vazio = o daemon não publica o MCP na 443 (ou é antigo e não
            -- conhece o campo): a tela diz o que falta.
            server_mcp_https_url = daemon_settings.mcp_https_url or "",
        }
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
    local claude_header = if api.token
        then string.format(' --header "Authorization: Bearer %s"', api.token)
        else ""
    -- O comando que liga o Claude Code ao MCP deste servidor, pronto para
    -- colar num terminal: o token já resolvido, sem `curl /api/login` no meio.
    WebStore.set {
        server_mcp_command = "claude mcp add --transport http --scope "
            .. "user "
            .. "rustploy "
            .. api.base_url
            .. "/mcp"
            .. claude_header,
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
    Settings.update_app_check()
end

return M
