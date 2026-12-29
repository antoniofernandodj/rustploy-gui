--!strict
-- git.vm.luau — Settings → Git: o formulário de conexão de uma conta Gitea ou
-- GitHub. O que fala com a API mora em domain/git_provider.luau; a lista de
-- contas e a remoção continuam nos handlers de Settings.

local Helpers = require("../../../scripts/support/helpers")
local Rows = require("../../../scripts/types/rows")
local GitProvider = require("../../../scripts/domain/git_provider")

local function settings()
    return require("../../../scripts/handlers/settings/settings")
end

local function api()
    return require("../../../scripts/infra/state").api
end

local Mod = require("../../../scripts/handlers/settings/settings")
local State = require("../../../scripts/infra/state")

local H = {}

-- Quem (serviço ou job) ainda clona com esta conta, como "projeto/nome" — do
-- snapshot. Sem a conta o próximo deploy deles falha no clone. O daemon também
-- recusa a remoção (`InUse`) sem `force`.
function H.git_provider_users(provider_id: string): { string }
    local snap = State.snap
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

function H.git_provider_delete(provider_id: string): ()
    local api = State.api
    if not api then
        return
    end
    local users = H.git_provider_users(provider_id)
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
                "A conta será removida deste servidor. Nenhum serviço ou job "
                    .. "a usa hoje."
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
    toast {
        message = if git_provider_delete_ok
            then i18n.tr("provider removido")
            else tostring(git_provider_delete_response),
        kind = if git_provider_delete_ok then "success" else "error",
    }
    Mod.git_provider_refresh_list()
end

return {
    state = {
        kind = "gitea",
        mode = "oauth",
        name = "",
        base_url = "",
        client_id = "",
        client_secret = "",
        pat = "",
        message = "",
        oauth_url = "",
        modes = json.array({}) :: { Rows.Option },
    },
    init = function(vm: HomeSettingsGitVm)
        vm.modes = json.array({
            { id = "oauth", label = "OAuth2" },
            { id = "pat", label = "Token (PAT)" },
        })
    end,

    computed = {
        is_github = function(vm: HomeSettingsGitVm)
            return vm.kind == "github"
        end,
        -- A redirect URI tem path por provedor (/oauth/gitea/callback ×
        -- /oauth/github/callback) e usa a base pública do daemon.
        redirect = function(vm: HomeSettingsGitVm)
            return Helpers.oauth_redirect_uri(vm.props.public_base, vm.kind)
        end,
    },

    commands = {
        git_provider_delete = function(_vm: HomeSettingsGitVm, arg: string)
            H.git_provider_delete(arg)
        end,
        pick_kind = function(vm: HomeSettingsGitVm, kind: string)
            vm.kind = if kind == "github" then "github" else "gitea"
            -- GitHub conecta ao github.com por padrão; o nome nasce "GitHub".
            if
                vm.kind == "github"
                and Helpers.trim(vm.base_url) == ""
                and Helpers.trim(vm.name) == ""
            then
                vm.name = "GitHub"
            end
        end,

        connect = function(vm: HomeSettingsGitVm)
            local client = api()
            if not client then
                return
            end
            vm.oauth_url = ""
            vm.message = i18n.tr("conectando…")
            local result = GitProvider.connect(client, {
                kind = vm.kind,
                mode = vm.mode,
                name = vm.name,
                base_url = vm.base_url,
                client_id = vm.client_id,
                client_secret = vm.client_secret,
                pat = vm.pat,
            })
            vm.message = result.message
            vm.oauth_url = result.oauth_url
            if result.created then
                vm:reset(
                    "name",
                    "base_url",
                    "client_id",
                    "client_secret",
                    "pat"
                )
                settings().git_provider_refresh_list()
            end
        end,

        refresh = function(_vm: HomeSettingsGitVm)
            if api() then
                settings().git_provider_refresh_list()
            end
        end,

        copy_redirect = function(vm: HomeSettingsGitVm)
            copy(vm.redirect)
            toast {
                message = i18n.tr("Copiado para a área de transferência"),
                kind = "success",
            }
        end,
    },
}
