--!strict
--!nolint FunctionUnused
-- handlers/settings/language.luau — idioma da interface: restaura o escolhido
-- da última vez, troca ao vivo e lembra. O catálogo está em locales/ (en.json
-- e pt-BR.json); a locale ativa é a chave `__locale` do contexto, e
-- `i18n.set_locale` a espalha para todas as janelas abertas. Inglês é o
-- padrão.

local Stores = require("../../infra/screen_stores")
local STORAGE_KEY = "language"
local LANGUAGE_ENGLISH = "en"
local LANGUAGE_PORTUGUESE = "pt-BR"
local M = {}

-- Aplica a locale na tela. Qual botão está marcado sai de `__locale`, no
-- próprio `.gv`: vale em qualquer janela, sem estado para preencher.
local function language_apply(locale: string): ()
    -- A linha de status da tela de login é um texto gravado em estado (não se
    -- reavalia sozinha): se ela ainda mostra o "pronto para conectar" da
    -- subida, reescreve no idioma novo.
    local status_was_ready = Stores.login.status_line
        == i18n.tr("pronto para conectar")
    i18n.set_locale(locale)
    if status_was_ready then
        Stores.login.set { status_line = i18n.tr("pronto para conectar") }
    end
end

-- Chamado uma vez na subida da janela principal.
function M.restore(): ()
    local stored_language = storage.get(STORAGE_KEY)
    if type(stored_language) == "string" and stored_language ~= "" then
        language_apply(stored_language)
    else
        language_apply(LANGUAGE_ENGLISH)
    end
end

-- Troca, lembra e avisa as outras janelas: o `storage` é um arquivo por
-- janela, e é o da principal que `restore` lê na próxima subida.
local function language_choose(locale: string): ()
    language_apply(locale)
    storage.set(STORAGE_KEY, locale)
    broadcast("language_changed", { locale = locale })
end

-- A principal guarda a escolha feita noutra janela.
function M.remember(locale: string): ()
    if locale ~= "" then
        storage.set(STORAGE_KEY, locale)
    end
end

function M.language_select_english(): ()
    language_choose(LANGUAGE_ENGLISH)
end

function M.language_select_portuguese(): ()
    language_choose(LANGUAGE_PORTUGUESE)
end

return M
