--!strict
-- git.vm.luau — Settings → Git: o formulário de conexão de uma conta Gitea ou
-- GitHub. O que fala com a API mora em domain/git_provider.luau; a lista de
-- contas e a remoção continuam nos handlers de Settings.

local Helpers = require("../../../scripts/support/helpers")
local GitProvider = require("../../../scripts/domain/git_provider")

local function settings(): any
    return require("../../../scripts/handlers/settings/settings")
end

local function api(): any
    return require("../../../scripts/infra/state").api
end

local function settings_handlers(): any
    return require("../../../scripts/handlers/settings/settings")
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
    },

    computed = {
        is_github = function(vm)
            return vm.kind == "github"
        end,
        -- A redirect URI tem path por provedor (/oauth/gitea/callback ×
        -- /oauth/github/callback) e usa a base pública do daemon.
        redirect = function(vm)
            return Helpers.oauth_redirect_uri(vm.props.public_base, vm.kind)
        end,
    },

    commands = {
        git_provider_delete = function(_vm, arg: any)
            settings_handlers().git_provider_delete(arg)
        end,
        pick_kind = function(vm, kind: string)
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

        connect = function(vm)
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

        refresh = function(_vm)
            if api() then
                settings().git_provider_refresh_list()
            end
        end,

        copy_redirect = function(vm)
            copy(vm.redirect)
            toast {
                message = i18n.tr("Copiado para a área de transferência"),
                kind = "success",
            }
        end,
    },
}
