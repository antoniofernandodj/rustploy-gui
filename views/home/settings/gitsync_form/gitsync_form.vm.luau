--!strict
local Stores = require("../../../scripts/infra/screen_stores")
local Rows = require("../../../scripts/types/rows")
local Mod = require("../../../scripts/handlers/settings/state_git")
local State = require("../../../scripts/infra/state")
local Helpers = require("../../../scripts/support/helpers")
local Git = require("../../../scripts/presentation/git")

local H = {}

-- Liga/desliga/configura. O daemon RECUSA ligar com valor em claro no estado
-- (a lista da auditoria, mais abaixo, diz quais).
-- O que o comando junta do `vm` para gravar.
type Form = {
    mode: string,
    remote: string,
    branch: string,
    provider_id: string,
}

function H.save(form: Form): ()
    local api = State.api
    if not api then
        return
    end
    local remote = Helpers.trim(form.remote)
    local branch = Helpers.trim(form.branch)
    local provider_id = form.provider_id or ""
    local ok, response = api:rpc_checked {
        StateGitConfigure = {
            mode = form.mode or "off",
            remote = (remote ~= "" and remote or nil),
            branch = (branch ~= "" and branch or nil),
            provider_id = (provider_id ~= "" and provider_id or nil),
        },
    }
    if ok then
        Stores.state_git.set("state_git_form_mode", form.mode)
        Stores.state_git.set("state_git_form_remote", remote)
        Stores.state_git.set("state_git_form_branch", branch)
        Stores.state_git.set("state_git_form_provider_id", provider_id)
    end
    Mod.finish(ok, response, i18n.tr("sincronização configurada"))
end

-- Limpa a configuração do sync: modo `off` e sem repositório, branch nem
-- conta. O daemon apaga as chaves (`StateGitConfigure` com tudo vazio) e para
-- de commitar/empurrar; a pasta local do histórico e o repositório remoto
-- ficam como estão. Era a única saída de uma configuração errada (ex.:
-- servidor local apontando para o repositório de prod).
function H.state_git_clear(): ()
    local api = State.api
    if not api then
        return
    end
    local confirmed = confirm {
        title = i18n.tr("Limpar a configuração da sincronização?"),
        message = i18n.tr(
            "O servidor deixa de commitar e de empurrar o estado. O "
                .. "repositório remoto e o histórico já gravado não são "
                .. "apagados; dá para configurar de novo depois."
        ),
        confirm_label = i18n.tr("Limpar"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    local ok, response = api:rpc_checked {
        StateGitConfigure = { mode = "off" },
    }
    if ok then
        Stores.state_git.set {
            state_git_form_mode = "off",
            state_git_form_remote = "",
            state_git_form_branch = "main",
            state_git_form_provider_id = "",
        }
    end
    Mod.finish(
        ok,
        response,
        i18n.tr("configuração da sincronização limpa")
    )
end

-- "Sincronizar agora": commit pendente, fetch, aplicação do que veio de fora e
-- push.
function H.state_git_sync_now(): ()
    local api = State.api
    if not api then
        return
    end
    local ok, response = api:rpc_checked("StateGitSyncNow")
    Mod.finish(ok, response, i18n.tr("sincronizado"))
end

-- As branches do repositório `full_name`; `chosen` continua escolhida mesmo se
-- a conta não a devolver.
function H.load_branches(
    vm: HomeSettingsGitsyncFormVm,
    full_name: string,
    chosen: string
): ()
    vm.branch = chosen
    vm.branches = Git.git_branches({}, chosen)
    local api = State.api
    if not api then
        return
    end
    vm.git_message = i18n.tr("carregando branches…")
    vm.git_busy = true
    local ok, response = api:rpc {
        GitBranchList = {
            provider_id = vm.provider_id,
            repo_full_name = full_name,
        },
    }
    vm.git_busy = false
    if ok and response.GitBranches then
        vm.branches = Git.git_branches(response.GitBranches, chosen)
        vm.git_message = ""
    else
        vm.git_message = i18n.tr("erro ao listar branches")
    end
end

-- Os repositórios da conta escolhida. O repositório já configurado, se estiver
-- entre eles, aparece pelo nome e não pelo endereço.
function H.load_repos(vm: HomeSettingsGitsyncFormVm): ()
    vm.repos = json.array({})
    local api = State.api
    if not api or vm.provider_id == "" then
        return
    end
    vm.git_message = i18n.tr("carregando repositórios…")
    vm.git_busy = true
    local ok, response =
        api:rpc { GitRepoList = { provider_id = vm.provider_id } }
    vm.git_busy = false
    if not (ok and response.GitRepos) then
        vm.git_message = i18n.tr("erro ao listar repositórios")
        return
    end
    vm.repos = Git.git_repos(response.GitRepos)
    vm.git_message = tostring(#response.GitRepos)
        .. i18n.tr(" repositório(s)")
    for _, repo in ipairs(vm.repos) do
        if repo.clone_url == vm.remote then
            vm.repo_label = repo.full_name
            vm.repo_query = repo.full_name
            H.load_branches(vm, repo.full_name, vm.branch)
            return
        end
    end
end

function H.pick_repo(vm: HomeSettingsGitsyncFormVm, full_name: string): ()
    for _, repo in ipairs(vm.repos) do
        if repo.full_name == full_name then
            vm.remote = repo.clone_url
            vm.repo_label = full_name
            vm.repo_query = full_name
            -- Repositório vazio não tem branch nenhuma: o daemon cria esta.
            local branch = repo.default_branch or ""
            H.load_branches(
                vm,
                full_name,
                if branch ~= "" then branch else "main"
            )
            return
        end
    end
end

return {
    store = Stores.of(Stores.gitsync_form_shared, Stores.state_git),
    state = {
        mode = "off",
        remote = "",
        branch = "main",
        provider_id = "",
        modes = json.array({}) :: { Rows.Option },
        -- `remote` é o endereço gravado; `repo_label`, como o repositório
        -- escolhido aparece; `repo_query`, o que está escrito no campo.
        repo_label = "",
        repo_query = "",
        repos = json.array({}) :: { Git.GitRepoRow },
        branches = json.array({}) :: { Git.GitBranchRow },
        git_message = "",
        git_busy = false,
    },
    reset_on = {
        "saved_mode",
        "saved_remote",
        "saved_branch",
        "saved_provider_id",
    },
    init = function(vm: HomeSettingsGitsyncFormVm)
        vm.modes = json.array({
            { id = "off", label = i18n.tr("Desligado") },
            { id = "commit", label = i18n.tr("Só commit (local)") },
            { id = "sync", label = i18n.tr("Sincronizar") },
        })
        vm.mode = tostring(vm.props.saved_mode or "off")
        vm.remote = tostring(vm.props.saved_remote or "")
        vm.branch = tostring(vm.props.saved_branch or "main")
        vm.provider_id = tostring(vm.props.saved_provider_id or "")
        vm.repo_label = vm.remote
        vm.repo_query = vm.remote
        vm.branches = Git.git_branches({}, vm.branch)
        if vm.mode == "sync" then
            H.load_repos(vm)
        end
    end,
    commands = {
        state_git_clear = function(_vm: HomeSettingsGitsyncFormVm)
            H.state_git_clear()
        end,
        state_git_sync_now = function(_vm: HomeSettingsGitsyncFormVm)
            H.state_git_sync_now()
        end,
        pick_account = function(
            vm: HomeSettingsGitsyncFormVm,
            provider_id: string
        )
            vm.provider_id = provider_id
            H.load_repos(vm)
        end,
        pick_repo = function(vm: HomeSettingsGitsyncFormVm, full_name: string)
            H.pick_repo(vm, full_name)
        end,
        save = function(vm: HomeSettingsGitsyncFormVm)
            if
                vm.mode == "sync"
                and not Git.is_repo_chosen(vm.repo_query, vm.repo_label)
            then
                toast {
                    message = i18n.tr("Escolha um repositório da lista."),
                    kind = "error",
                }
                return
            end
            H.save {
                mode = vm.mode,
                remote = vm.remote,
                branch = vm.branch,
                provider_id = vm.provider_id,
            }
        end,
    },
}
