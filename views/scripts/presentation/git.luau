--!strict
-- presentation/git.luau — builders dos provedores/repositórios/branches Git
-- conectados (Gitea/GitHub) — Settings → Git e o picker da aba General do
-- serviço.

local Util = require("util")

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

function M.git_providers(providers: { any }?): string
    local rows = {}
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

export type GitRepoRow = {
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
            full_name = repository.full_name,
            clone_url = repository.clone_url,
            default_branch = repository.default_branch,
            private = repository.private and "private" or "public",
        })
    end
    return json.array(rows)
end

function M.git_branches(branches: { any }?): { GitBranchRow }
    local rows: { GitBranchRow } = {}
    for _, branch in ipairs(branches or {}) do
        table.insert(rows, { name = branch.name })
    end
    return json.array(rows)
end

return M
