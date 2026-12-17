--!strict
-- gitsync.vm.luau — os botões da tela; a lógica está nos handlers.

local Protocol = require("../../../scripts/types/protocol")
local Stores = require("../../../scripts/infra/screen_stores")
local StateGitStore = Stores.state_git
local function recovery_key()
    return require("../../../scripts/handlers/settings/recovery_key")
end

local Mod = require("../../../scripts/handlers/settings/state_git")
local State = require("../../../scripts/infra/state")
local StateGit = require("../../../scripts/presentation/state_git")
local ExplorerLinks = require("../../../scripts/handlers/shell/explorer_links")
local Stream = require("../../../scripts/handlers/shell/stream")

local H = {}

-- Depois de resolver à mão (por SSH): o daemon RELÊ a pasta e valida antes de
-- voltar a andar. Se o histórico continua divergido, pausa de novo — e o aviso
-- diz isso.
function H.state_git_resume(): ()
    local api = State.api
    if not api then
        return
    end
    local ok, response = api:rpc_checked("StateGitResume")
    local status = ok and response.StateGit or nil
    if status ~= nil and status.paused_reason ~= nil then
        StateGitStore.set {
            state_git_message = i18n.tr("o histórico continua divergido"),
        }
        toast { message = StateGitStore.state_git_message, kind = "warning" }
        Stream.refresh_now()
        return
    end
    Mod.finish(ok, response, i18n.tr("sincronização retomada"))
end

function H.resolve(
    choice: Protocol.StateGitResolveChoice,
    question: string
): ()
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
    Mod.finish(ok, response, i18n.tr("divergência resolvida"))
end

function H.state_git_resolve_remote(): ()
    H.resolve(
        "UseRemote",
        i18n.tr(
            "Usar o do repositório? O que só o servidor tem será descartado "
                .. "(fica salvo numa branch rustploy-backup/local-… no "
                .. "servidor)."
        )
    )
end

function H.state_git_resolve_local(): ()
    H.resolve(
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
function H.state_git_dismiss_removal(removal_id: string): ()
    if
        not confirm {
            title = i18n.tr("Esquecer este aviso?"),
            message = i18n.tr(
                "A marca de removido no git sai da lista. Nada é apagado no "
                    .. "servidor nem no repositório."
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

function H.set_allowed(index: string, allowed: boolean): ()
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
function H.state_git_allow_finding(index: string): ()
    H.set_allowed(index, true)
end

function H.state_git_block_again(index: string): ()
    H.set_allowed(index, false)
end

-- Abre no Explorador a aba em que o achado se edita.
function H.state_git_open_finding(index: string): ()
    local snap = State.snap
    local finding = snap and (snap.infra_audit or {})[tonumber(index) or 0]
    local target = finding and StateGit.audit_target(finding, snap)
    if target then
        ExplorerLinks.open(target.kind, target.id, target.tab)
    end
end

function H.infra_download(vm: HomeSettingsGitsyncVm): ()
    local api = State.api
    if not api then
        return
    end

    -- `save_file` (SUSPENDE): o usuário escolhe o caminho do .zip.
    local zip_path = save_file {
        title = i18n.tr("Baixar a infra"),
        default_name = "rustploy-infra.zip",
        filters = { { name = "Zip", extensions = { "zip" } } },
    }
    if not zip_path then
        return
    end
    if not string.match(zip_path, "%.zip$") then
        zip_path = zip_path .. ".zip"
    end

    vm.download_message = i18n.tr("baixando…")
    local infra_download_ok, infra_download_response =
        api:rpc_checked("InfraDownload")
    if
        not infra_download_ok
        or type(infra_download_response) ~= "table"
        or not infra_download_response.InfraFiles
    then
        vm.download_message = i18n.tr("erro: ")
            .. tostring(infra_download_response)
        toast { message = tostring(infra_download_response), kind = "error" }
        return
    end

    local entries = {}
    for _, file in ipairs(infra_download_response.InfraFiles) do
        table.insert(entries, { name = file.path, text = file.content })
    end
    local zip_write_ok, zip_write_error = zip_write(zip_path, entries)
    if not zip_write_ok then
        vm.download_message = i18n.tr("erro ao gravar o zip: ")
            .. tostring(zip_write_error)
        toast {
            message = i18n.tr("Falha ao gravar o zip: ")
                .. tostring(zip_write_error),
            kind = "error",
        }
        return
    end
    vm.download_message = i18n.tr("salvo em ") .. zip_path
    toast { message = i18n.tr("Infra baixada"), kind = "success" }
end

return {
    store = Stores.state_git,
    state = { download_message = "" },
    commands = {
        recovery_key_open = function(_vm: HomeSettingsGitsyncVm)
            recovery_key().recovery_key_open()
        end,
        infra_download = function(vm: HomeSettingsGitsyncVm)
            H.infra_download(vm)
        end,
        state_git_resume = function(_vm: HomeSettingsGitsyncVm)
            H.state_git_resume()
        end,
        state_git_resolve_remote = function(_vm: HomeSettingsGitsyncVm)
            H.state_git_resolve_remote()
        end,
        state_git_resolve_local = function(_vm: HomeSettingsGitsyncVm)
            H.state_git_resolve_local()
        end,
        state_git_dismiss_removal = function(
            _vm: HomeSettingsGitsyncVm,
            arg: string
        )
            H.state_git_dismiss_removal(arg)
        end,
        state_git_allow_finding = function(
            _vm: HomeSettingsGitsyncVm,
            arg: string
        )
            H.state_git_allow_finding(arg)
        end,
        state_git_open_finding = function(
            _vm: HomeSettingsGitsyncVm,
            arg: string
        )
            H.state_git_open_finding(arg)
        end,
        state_git_block_again = function(
            _vm: HomeSettingsGitsyncVm,
            arg: string
        )
            H.state_git_block_again(arg)
        end,
    },
}
