--!strict
-- domain/git_provider.luau — conectar uma conta Git (Gitea ou GitHub) ao
-- servidor: monta o comando a partir do formulário e fala com a API. Não
-- escreve em store, não abre toast nem diálogo: devolve o resultado e quem
-- chama (comando de ViewModel) decide o que mostrar.

local Protocol = require("../types/protocol")
local Api = require("../infra/net/api")
local Helpers = require("../support/helpers")

local M = {}

export type Form = {
    kind: string,
    mode: string,
    name: string,
    base_url: string,
    client_id: string,
    client_secret: string,
    pat: string,
}

-- O nome do provedor para o usuário.
function M.label(kind: string): string
    return if kind == "github" then "GitHub" else "Gitea"
end

-- O comando de criação ou, no lugar dele, o motivo de o formulário não servir.
-- A variante `GitProviderCreate` do `Command`.
type CreateCommand = {
    GitProviderCreate: {
        kind: Protocol.GitProviderKind,
        name: string,
        base_url: string,
        auth_mode: Protocol.GitAuthMode,
        oauth_client_id: string?,
        oauth_client_secret: string?,
        pat: string?,
    },
}

function M.create_command(form: Form): (CreateCommand?, string?)
    local is_github = form.kind == "github"
    local base = Helpers.trim(form.base_url)
    -- GitHub conecta ao github.com por padrão; a Base URL só é preenchida
    -- para GitHub Enterprise Server. Gitea sempre exige a Base URL.
    if base == "" then
        if is_github then
            base = "https://github.com"
        else
            return nil, i18n.tr("informe a Base URL do Gitea")
        end
    end
    local name = Helpers.trim(form.name)
    if name == "" then
        name = M.label(form.kind)
    end
    local kind_wire: Protocol.GitProviderKind = if is_github
        then "Github"
        else "Gitea"
    if form.mode ~= "pat" then
        local client_id = Helpers.trim(form.client_id)
        if client_id == "" or Helpers.trim(form.client_secret) == "" then
            return nil, i18n.tr("Client ID e Client Secret são obrigatórios")
        end
        return {
            GitProviderCreate = {
                kind = kind_wire,
                name = name,
                base_url = base,
                auth_mode = "OAuth",
                oauth_client_id = client_id,
                oauth_client_secret = form.client_secret,
                pat = nil,
            },
        },
            nil
    end
    if Helpers.trim(form.pat) == "" then
        return nil, i18n.tr("informe o Personal Access Token")
    end
    return {
        GitProviderCreate = {
            kind = kind_wire,
            name = name,
            base_url = base,
            auth_mode = "Pat",
            oauth_client_id = nil,
            oauth_client_secret = nil,
            pat = form.pat,
        },
    },
        nil
end

export type Result = {
    created: boolean,
    message: string,
    oauth_url: string,
}

-- Cria a conta e, no OAuth, pede a URL de autorização (o Luau não abre o
-- navegador: a tela abre a URL). `created` diz se a conta passou a existir
-- (é quando o formulário pode ser limpo).
function M.connect(api: Api.Client, form: Form): Result
    local command, problem = M.create_command(form)
    if command == nil then
        return { created = false, message = problem or "", oauth_url = "" }
    end
    local ok, response = api:rpc(command)
    if not ok or not response.GitProviderInfo then
        return {
            created = false,
            message = i18n.tr("erro: ") .. (if ok
                then i18n.tr("resposta inesperada")
                else tostring(response)),
            oauth_url = "",
        }
    end
    if form.mode == "pat" then
        return {
            created = true,
            message = i18n.tr("conta ") .. M.label(form.kind) .. i18n.tr(
                " conectada ✓"
            ),
            oauth_url = "",
        }
    end
    local start_ok, start_response = api:rpc {
        GitOAuthStart = { provider_id = response.GitProviderInfo.id },
    }
    if start_ok and start_response.OAuthUrl then
        return {
            created = true,
            message = i18n.tr("abra para autorizar: ")
                .. start_response.OAuthUrl,
            oauth_url = start_response.OAuthUrl,
        }
    end
    return {
        created = true,
        message = i18n.tr("provider criado; inicie o OAuth manualmente"),
        oauth_url = "",
    }
end

return M
