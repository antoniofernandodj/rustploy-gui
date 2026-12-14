--!strict
local Stores = require("../../../scripts/infra/screen_stores")
local Mod = require("../../../scripts/handlers/settings/state_git")
local State = require("../../../scripts/infra/state")
local Helpers = require("../../../scripts/support/helpers")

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

return {
    store = Stores.of(Stores.gitsync_form_shared, Stores.state_git),
    state = {
        mode = "off",
        remote = "",
        branch = "main",
        provider_id = "",
        modes = json.array({}),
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
    end,
    commands = {
        state_git_clear = function(_vm: HomeSettingsGitsyncFormVm)
            H.state_git_clear()
        end,
        state_git_sync_now = function(_vm: HomeSettingsGitsyncFormVm)
            H.state_git_sync_now()
        end,
        save = function(vm: HomeSettingsGitsyncFormVm)
            H.save {
                mode = vm.mode,
                remote = vm.remote,
                branch = vm.branch,
                provider_id = vm.provider_id,
            }
        end,
    },
}
