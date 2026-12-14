--!strict
local Stores = require("../../../scripts/infra/screen_stores")
local Mod = require("../../../scripts/handlers/settings/recovery_key")
local State = require("../../../scripts/infra/state")
local Helpers = require("../../../scripts/support/helpers")

local H = {}

--- O que falta para gerar o arquivo, ou `nil` se está tudo lá. O daemon
--- confere de novo (e recusa antes de trocar a chave); isto só poupa a ida.
function H.missing_field(remote_text: string, provider_id: string): string?
    local remote = Helpers.trim(remote_text)
    if remote == "" then
        return i18n.tr("informe o repositório da infra")
    end
    local local_remote = remote:match("^file://") ~= nil
        or remote:sub(1, 1) == "/"
    if not local_remote and remote:match("^https://") == nil then
        return i18n.tr(
            "o repositório da infra precisa ser https://… (endereços SSH, "
                .. "git@…, não são aceitos)"
        )
    end
    if not local_remote and provider_id == "" then
        return i18n.tr("escolha a conta Git cujo token vai no arquivo")
    end
    return nil
end

--- Gera a chave e já baixa o arquivo de recuperação em Downloads. Havendo
--- chave, pede confirmação (a antiga deixa de cifrar).
-- O que o comando junta do `vm` para gravar.
type Form = {
    remote: string,
    branch: string,
    provider_id: string,
}

function H.generate(form: Form): ()
    Mod.set_defaults()
    local api = State.api
    if not api then
        return
    end
    local missing = H.missing_field(form.remote, form.provider_id)
    if missing ~= nil then
        toast { message = missing, kind = "error" }
        return
    end
    local replace = Stores.recoverykey.recovery_key_configured == true
    if replace then
        local confirmed = confirm {
            title = i18n.tr("Trocar a chave de recuperação?"),
            message = i18n.tr(
                "A chave nova cifra tudo daqui em diante e os segredos de "
                    .. "hoje são recifrados para ela. Mas os backups de dados "
                    .. "que já estão no S3 e o histórico do git NÃO mudam: "
                    .. "continuam abrindo só com a chave antiga. Guarde-a "
                    .. "enquanto precisar deles, ou refaça os backups logo "
                    .. "depois da troca."
            ),
            confirm_label = i18n.tr("Trocar chave"),
            destructive = true,
        }
        if not confirmed then
            return
        end
    end
    local branch = Helpers.trim(form.branch)
    local provider_id = form.provider_id or ""
    local ok, response = api:rpc_checked {
        RecoveryKeyGenerate = {
            replace = replace,
            infra_remote = Helpers.trim(form.remote),
            infra_branch = if branch ~= "" then branch else nil,
            provider_id = if provider_id ~= "" then provider_id else nil,
        },
    }
    if
        not ok
        or type(response) ~= "table"
        or response.RecoveryKeyGenerated == nil
    then
        toast { message = tostring(response), kind = "error" }
        return
    end
    local generated = response.RecoveryKeyGenerated
    Stores.recoverykey.set { recovery_key_configured = true }
    Stores.recoverykey.set("recovery_key_public", generated.public_key)
    Stores.recoverykey.set { recovery_key_generated = true }
    Mod.refresh_flags()
    Stores.recoverykey.set("recovery_key_private", generated.private_key)
    State.session.recovery_key_filename = generated.suggested_filename
    State.session.recovery_key_contents = generated.file_base64 or ""
    Stores.recoverykey.set { recovery_key_warning = generated.warning or "" }
    -- o aviso de "sem chave" das abas Backups e Sincronização some sem esperar
    -- a releitura
    Stores.state_git.set { state_git_recovery_missing = false }
    Mod.save_file_now()
end

return {
    store = Stores.of(Stores.recovery_file_form, Stores.gitsync_form_shared),
    state = { remote = "", branch = "", provider_id = "" },
    reset_on = { "saved_remote", "saved_branch", "saved_provider_id" },
    init = function(vm: HomeSettingsRecoveryFileFormVm)
        vm.remote = tostring(vm.props.saved_remote or "")
        vm.branch = tostring(vm.props.saved_branch or "")
        vm.provider_id = tostring(vm.props.saved_provider_id or "")
    end,
    commands = {
        generate = function(vm: HomeSettingsRecoveryFileFormVm)
            H.generate {
                remote = vm.remote,
                branch = vm.branch,
                provider_id = vm.provider_id,
            }
        end,
    },
}
