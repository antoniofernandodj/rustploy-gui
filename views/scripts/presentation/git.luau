--!strict
-- presentation/git.luau — builders dos provedores/repositórios/branches Git
-- conectados (Gitea/GitHub) — Settings → Git e o picker da aba General do
-- serviço.

local Util = require("util")
local Helpers = require("../support/helpers")

-- Rótulo amigável do tipo de provedor a partir do enum do wire
-- (GitProviderKind).
local function kind_label(kind: any): string
    if kind == "Github" then
        return "GitHub"
    elseif kind == "Gitea" then
        return "Gitea"
    end
    return tostring(kind or "Git")
end

local M = {}

export type GitProviderRow = {
    id: string,
    name: string,
    kind: string,
    display: string,
    base_url: string,
    auth_mode: string,
    account: string,
    account_login: string,
    connected: boolean,
}

function M.git_providers(providers: { any }?): string
    local rows: { GitProviderRow } = {}
    for _, provider in ipairs(providers or {}) do
        local login = provider.account and provider.account.login or nil
        local connected = login ~= nil
        local display: string
        local account_lbl: string
        local account_login: string
        if connected then
            display = tostring(provider.name or "")
                .. " (@"
                .. tostring(login or "")
                .. ")"
            account_lbl = "@" .. tostring(login or "")
            account_login = tostring(login or "")
        else
            display = tostring(provider.name or "")
                .. i18n.tr(" — não conectado")
            account_lbl = i18n.tr("(pendente — autorize no navegador)")
            account_login = i18n.tr("não conectado")
        end
        local auth_mode = (provider.auth_mode == "OAuth") and "OAuth2" or "PAT"
        table.insert(rows, {
            id = provider.id,
            name = provider.name,
            kind = kind_label(provider.kind),
            display = display,
            base_url = provider.base_url,
            auth_mode = auth_mode,
            account = account_lbl,
            account_login = account_login,
            connected = connected and true or false,
        })
    end
    return Util.encode_array(rows)
end

-- `id` e `label` são o que o campo com filtro (autocomplete) lê.
export type GitRepoRow = {
    id: string,
    label: string,
    full_name: string,
    clone_url: string,
    default_branch: string,
    private: string,
}

-- A linha da lista do provedor é o repositório gravado? Pelo ID, quando há: a
-- URL gravada pode ser de antes de um rename.
function M.is_same_repo(
    repository: { id: string?, clone_url: string },
    url: string?,
    repo_id: string?
): boolean
    if repo_id and repo_id ~= "" and repository.id then
        return repository.id == repo_id
    end
    return repository.clone_url == url
end

export type GitBranchRow = { name: string }

function M.git_repos(repositories: { any }?): { GitRepoRow }
    local rows: { GitRepoRow } = {}
    for _, repository in ipairs(repositories or {}) do
        table.insert(rows, {
            id = repository.full_name,
            label = repository.full_name,
            full_name = repository.full_name,
            clone_url = repository.clone_url,
            default_branch = repository.default_branch,
            private = repository.private and "private" or "public",
        })
    end
    return json.array(rows)
end

--- As branches da lista. `chosen` (a gravada) entra mesmo se o provedor não a
--- devolver: sem ela a lista apareceria vazia e salvar trocaria a branch.
function M.git_branches(branches: { any }?, chosen: string?): { GitBranchRow }
    local rows: { GitBranchRow } = {}
    local has_chosen = chosen == nil or chosen == ""
    for _, branch in ipairs(branches or {}) do
        has_chosen = has_chosen or branch.name == chosen
        table.insert(rows, { name = branch.name })
    end
    if not has_chosen then
        table.insert(rows, 1, { name = tostring(chosen) })
    end
    return json.array(rows)
end

--- O texto do campo com filtro ainda é o do repositório escolhido? Se não, a
--- pessoa digitou e não escolheu nada da lista.
function M.is_repo_chosen(typed: string, chosen: string): boolean
    return chosen ~= "" and Helpers.trim(typed) == chosen
end

return M
