--!strict
--!nolint FunctionUnused
-- handlers/settings/recovery_key.luau — Settings → Chave de recuperação
-- (docs/arquivo/plano-chave-de-recuperacao.md). A webui faz o mesmo em
-- `webui/app.js` (`recoveryKey*`): mude os dois juntos.
--
-- O daemon guarda só a chave PÚBLICA; a privada volta uma única vez, na
-- resposta de `RecoveryKeyGenerate`, dentro do arquivo de recuperação
-- (`.rpkit`, binário) com o repositório da infra, a branch e o token da conta
-- escolhida (docs/arquivo/plano-arquivo-de-recuperacao.md). O arquivo é
-- gravado em Downloads na hora e fica no store só até a pessoa dizer
-- "guardei".

local Helpers = require("../../support/helpers")
local Stores = require("../../infra/screen_stores")
local RecoveryKey = Stores.recoverykey
local State = require("../../infra/state")
local Download = require("../../infra/download")

local M = {}

function M.set_defaults(): ()
    -- `recovery_key_warn` é o inverso de `configured`: o `.gv` só confia em
    -- `equals = true` para o botão de gerar (com `equals = false` sobre a
    -- string "false" do campo o botão sumia quando o servidor não tinha
    -- chave).
    Helpers.seed(RecoveryKey, {
        "recovery_key_configured",
        "recovery_key_warn",
        "recovery_key_load_error",
        "recovery_key_public",
        "recovery_key_generated",
        "recovery_key_private",
        "recovery_key_saved_message",
        "recovery_key_warning",
    })
    if Stores.recovery_file_form.recovery_key_generate_label == "" then
        Stores.recovery_file_form.set {
            recovery_key_generate_label = i18n.tr("Gerar e baixar"),
        }
    end
end

--- Deriva do estado (`configured`, `generated`) as flags e o rótulo que a tela
--- usa. A tela só confia em `equals = true` e em elementos soltos (coluna
--- condicional por fora do botão o escondia sem chave).
function M.refresh_flags(): ()
    local configured = RecoveryKey.recovery_key_configured == true
    local generated = RecoveryKey.recovery_key_generated == true
    RecoveryKey.set { recovery_key_missing = not configured }
    -- aviso de "trocar" só enquanto a privada NÃO está na tela (depois de
    -- gerar, o aviso de única cópia o substitui)
    RecoveryKey.set("recovery_key_warn", configured and not generated)
    Stores.recovery_file_form.set(
        "recovery_key_generate_label",
        if configured
            then i18n.tr("Gerar outra chave")
            else i18n.tr("Gerar e baixar")
    )
end

--- Lê se há chave configurada e qual é a pública.
function M.load(): ()
    M.set_defaults()
    local api = State.api
    if not api then
        return
    end
    local ok, response = api:rpc_checked("RecoveryKeyStatus")
    if ok and type(response) == "table" and response.RecoveryKey ~= nil then
        RecoveryKey.set {
            recovery_key_configured = response.RecoveryKey.configured == true,
            recovery_key_public = response.RecoveryKey.public_key or "",
            recovery_key_load_error = "",
        }
        M.refresh_flags()
    else
        -- Daemon antigo (sem o comando) ou fora do ar: não deixa a tela muda.
        RecoveryKey.set {
            recovery_key_load_error = i18n.tr(
                "Não consegui ler a chave de recuperação deste servidor "
                    .. "(o daemon é anterior à versão 0.1.57?): "
            ) .. tostring(response),
        }
    end
end

function M.save_file_now(): ()
    -- o daemon manda o arquivo binário em base64 (é JSON); grava os bytes
    local bytes, decode_error =
        base64.decode(State.session.recovery_key_contents)
    if bytes == nil then
        RecoveryKey.set { recovery_key_saved_message = tostring(decode_error) }
        toast {
            message = RecoveryKey.recovery_key_saved_message,
            kind = "error",
        }
        return
    end
    local saved, where = Download.save(
        State.session.recovery_key_filename,
        bytes,
        i18n.tr("Salvar o arquivo de recuperação")
    )
    if saved then
        RecoveryKey.set {
            recovery_key_saved_message = i18n.tr("salvo em ") .. where,
        }
        toast {
            message = RecoveryKey.recovery_key_saved_message,
            kind = "success",
        }
    else
        RecoveryKey.set("recovery_key_saved_message", where)
        toast { message = where, kind = "error" }
    end
end

--- Abre a aba (usada pelos avisos de "sem chave" em Backups e Sincronização).
function M.recovery_key_open(): ()
    Stores.navigation.set { view = "settings" }
    Stores.settings.set { settings_tab = "recoverykey" }
    M.load()
end

return M
