--!strict
--!nolint FunctionUnused
-- handlers/services/detail/gitea_picker.luau — picker Gitea (conta → repos → branches).
-- Parte de handlers/services/services.luau (a fachada); as funções ficam em `M`
-- (detail/hub.luau), a tabela única que os consumidores e os testes enxergam.

local Common = require("common")
local State = require("../../../infra/state")
local Helpers = require("../../../support/helpers")
local format = require("../../../presentation/format")
local M = require("hub")

function M.gitea_account_picked(provider_id: string): ()
    ctx.gitea_repos = json.array({})
    ctx.gitea_branches = json.array({})
    local api = State.api
    if not api or provider_id == "" then
        return
    end
    ctx.gitea_message = i18n.tr("carregando repositórios…")
    ctx.gitea_busy = true
    local git_repo_list_ok, git_repo_list_response =
        api:rpc { GitRepoList = { provider_id = provider_id } }
    ctx.gitea_busy = false
    if git_repo_list_ok and git_repo_list_response.GitRepos then
        ctx.gitea_repos = format.git_repos(git_repo_list_response.GitRepos)
        ctx.gitea_message = tostring(#git_repo_list_response.GitRepos)
            .. i18n.tr(" repositório(s)")
    else
        ctx.gitea_message = i18n.tr("erro ao listar repositórios")
    end
end

-- Devolve a URL de clone e a branch padrão do repositório escolhido.
function M.gitea_repo_picked(
    provider_id: string,
    full_name: string
): (string?, string?)
    local clone_url: string? = nil
    local default_branch: string? = nil
    if not full_name then
        return nil, nil
    end
    -- Resolve clone_url/branch a partir da lista já carregada.
    local json_decode_ok, repos = Helpers.decode_list(ctx.gitea_repos)
    if json_decode_ok and type(repos) == "table" then
        for _, repo in ipairs(repos) do
            if repo.full_name == full_name then
                if repo.clone_url and repo.clone_url ~= "" then
                    clone_url = repo.clone_url
                end
                if repo.default_branch and repo.default_branch ~= "" then
                    default_branch = repo.default_branch
                end
                break
            end
        end
    end
    ctx.gitea_branches = json.array({})
    local api = State.api
    if not api or provider_id == "" then
        return clone_url, default_branch
    end
    ctx.gitea_message = i18n.tr("carregando branches…")
    ctx.gitea_busy = true
    local git_branch_list_ok, git_branch_list_response = api:rpc {
        GitBranchList = {
            provider_id = provider_id,
            repo_full_name = full_name,
        },
    }
    ctx.gitea_busy = false
    if git_branch_list_ok and git_branch_list_response.GitBranches then
        ctx.gitea_branches =
            format.git_branches(git_branch_list_response.GitBranches)
        ctx.gitea_message = tostring(#git_branch_list_response.GitBranches)
            .. " branch(es)"
    else
        ctx.gitea_message = i18n.tr("erro ao listar branches")
    end
    return clone_url, default_branch
end

return M
