--!strict
--!nolint FunctionUnused
-- handlers/settings/state_git.luau — Settings → Sync: a sincronização do estado de
-- infra com um repositório git (Fases 6 e 7 de
-- docs/arquivo/plano-backup-estado-em-git.md).
--
-- O STATUS não é buscado aqui: vem no snapshot (`snapshot.state_git`,
-- `snapshot.infra_audit`) e handlers/shell/stream.luau o espalha no `ctx` via
-- presentation/state_git.luau. Aqui só ficam as AÇÕES e o formulário. A webui faz o
-- mesmo em `webui/app.js` (`stateGit*`): mude os dois juntos.

local State = require("../../infra/state")
local Helpers = require("../../support/helpers")
local Stream = require("../shell/stream")

local M = {}

local function finish(
    ok: boolean,
    response: any,
    success_message: string
): boolean
    if ok then
        ctx.state_git_message = success_message
        toast { message = success_message, kind = "success" }
    else
        ctx.state_git_message = i18n.tr("erro: ") .. tostring(response)
        toast { message = ctx.state_git_message, kind = "error" }
    end
    Stream.refresh_now()
    return ok
end

-- Liga/desliga/configura. O daemon RECUSA ligar com valor em claro no estado
-- (a lista da auditoria, mais abaixo, diz quais).
function M.save(form: any): ()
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
        ctx.state_git_form_mode = form.mode
        ctx.state_git_form_remote = remote
        ctx.state_git_form_branch = branch
        ctx.state_git_form_provider_id = provider_id
    end
    finish(ok, response, i18n.tr("sincronização configurada"))
end

-- Limpa a configuração do sync: modo `off` e sem repositório, branch nem
-- conta. O daemon apaga as chaves (`StateGitConfigure` com tudo vazio) e para
-- de commitar/empurrar; a pasta local do histórico e o repositório remoto
-- ficam como estão. Era a única saída de uma configuração errada (ex.:
-- servidor local apontando para o repositório de prod).
function M.state_git_clear(): ()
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
        ctx.state_git_form_mode = "off"
        ctx.state_git_form_remote = ""
        ctx.state_git_form_branch = "main"
        ctx.state_git_form_provider_id = ""
    end
    finish(ok, response, i18n.tr("configuração da sincronização limpa"))
end

-- "Sincronizar agora": commit pendente, fetch, aplicação do que veio de fora e
-- push.
function M.state_git_sync_now(): ()
    local api = State.api
    if not api then
        return
    end
    local ok, response = api:rpc_checked("StateGitSyncNow")
    finish(ok, response, i18n.tr("sincronizado"))
end

-- Depois de resolver à mão (por SSH): o daemon RELÊ a pasta e valida antes de
-- voltar a andar. Se o histórico continua divergido, pausa de novo — e o aviso
-- diz isso.
function M.state_git_resume(): ()
    local api = State.api
    if not api then
        return
    end
    local ok, response = api:rpc_checked("StateGitResume")
    local status = ok and response.StateGit or nil
    if status ~= nil and status.paused_reason ~= nil then
        ctx.state_git_message = i18n.tr("o histórico continua divergido")
        toast { message = ctx.state_git_message, kind = "warning" }
        Stream.refresh_now()
        return
    end
    finish(ok, response, i18n.tr("sincronização retomada"))
end

local function resolve(choice: string, question: string): ()
    local api = State.api
    if not api then
        return
    end
    local confirmed = confirm {
        title = i18n.tr("Resolver a divergência?"),
        message = question,
        confirm_label = i18n.tr("Resolver"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    local ok, response =
        api:rpc_checked { StateGitResolve = { choice = choice } }
    finish(ok, response, i18n.tr("divergência resolvida"))
end

function M.state_git_resolve_remote(): ()
    resolve(
        "UseRemote",
        i18n.tr(
            "Usar o do repositório? O que só o servidor tem será descartado "
                .. "(fica salvo numa branch rustploy-backup/local-… no "
                .. "servidor)."
        )
    )
end

function M.state_git_resolve_local(): ()
    resolve(
        "UseLocal",
        i18n.tr(
            "Usar o do servidor? O que só o repositório tem será sobrescrito "
                .. "(fica salvo numa branch rustploy-backup/remote-… no "
                .. "próprio repositório)."
        )
    )
end

-- Esquece a marca "removido no git" (a pessoa decidiu manter o que ainda roda,
-- ou já limpou).
function M.state_git_dismiss_removal(removal_id: string): ()
    if
        not confirm {
            title = i18n.tr("Esquecer este aviso?"),
            message = i18n.tr(
                "A marca de removido no git sai da lista. Nada é apagado no servidor nem no repositório."
            ),
            confirm_label = i18n.tr("Esquecer"),
            destructive = true,
        }
    then
        return
    end
    local api = State.api
    if not api then
        return
    end
    local ok, response =
        api:rpc_checked { StateGitDismissRemoval = { id = removal_id } }
    if ok then
        Stream.refresh_now()
    else
        toast {
            message = i18n.tr("erro: ") .. tostring(response),
            kind = "error",
        }
    end
end

local function set_allowed(index: string, allowed: boolean): ()
    local api = State.api
    local snap = State.snap
    if not api or not snap then
        return
    end
    local finding = (snap.infra_audit or {})[tonumber(index) or 0]
    if finding == nil then
        return
    end
    local ok, response = api:rpc_checked {
        InfraAuditAllow = {
            project = finding.project,
            scope = finding.scope,
            what = finding.what,
            allowed = allowed,
        },
    }
    if ok then
        Stream.refresh_now()
    else
        toast {
            message = i18n.tr("erro: ") .. tostring(response),
            kind = "error",
        }
    end
end

-- Marca uma SUSPEITA da auditoria como "não é segredo" (certezas não podem).
function M.state_git_allow_finding(index: string): ()
    set_allowed(index, true)
end

function M.state_git_block_again(index: string): ()
    set_allowed(index, false)
end

return M
