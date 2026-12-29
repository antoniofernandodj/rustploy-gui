--!strict
-- handlers/projects/env_rows.luau — a linha de variável editável no lugar, na
-- aba Variáveis do projeto (shell/project_env.component.gv), na Environment do
-- serviço (service/environment.component.gv) e no painel das envs de um job
-- (components/job_env_panel.component.gv, que também roda dentro da janela
-- Novo/Editar job — por isso este módulo só depende de State, que é uma tabela
-- pura, e dos stores). A webui tem o mesmo desenho em webui/env_rows.js.
--
-- A chave e o valor são campos sem borda: clicar já edita. Nada grava sozinho:
-- digitar só muda o RASCUNHO, que é o estado do ViewModel da linha
-- (components/env_row.vm.luau); aí aparecem o OK e o ✕ (desfazer). O OK pede
-- confirmação e grava (EnvValueSet para o valor, EnvKeyRename para a chave). O
-- "usar secret" troca o campo do valor por uma lista com os secrets que a
-- variável pode usar (no serviço: os dele e os do projeto; no projeto: os do
-- projeto; no job: os dele, os do serviço gatilho e os do projeto).
--
-- Este módulo não fala com o daemon e não guarda rascunho: só publica a lista
-- crua do escopo e a lista de secrets, e tem as contas puras (o que mudou, a
-- confirmação) que o ViewModel da linha usa.

local Kinds = require("../../types/kinds")
local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local Helpers = require("../../support/helpers")
local Util = require("../../presentation/util")

local M = {}

-- Uma linha gravada como a lista publicada a traz (presentation/env: chave,
-- valor em claro ou o nome do secret). Tudo opcional: antes de o store chegar
-- a prop é "" e vira tabela vazia.
export type Row = {
    key: string?,
    value: string?,
    kind: string?,
    secret_name: string?,
}

export type Draft = {
    key: string,
    value: string,
    use_secret: boolean,
    secret: string,
}

-- A lista que o ForEach de cada escopo lê, e a de secrets do select.
local function publish_lists(
    scope: Kinds.EnvScope,
    rows: string,
    options: string
): ()
    if scope == "project" then
        Stores.project_env.set("project_env", rows)
        Stores.env_secret_options.set("project_env_secret_options", options)
    elseif scope == "service" then
        Stores.environment.set("service_env", rows)
        Stores.env_secret_options.set("service_env_secret_options", options)
    elseif scope == "job" then
        Stores.job_env_panel.set("job_env", rows)
        Stores.env_secret_options.set("job_env_secret_options", options)
    end
end

function M.is_secret_row(row: Row): boolean
    return row.kind == "secret"
end

-- O que está gravado, na forma do rascunho (o formulário da linha).
function M.saved_state(row: Row): Draft
    local is_secret = M.is_secret_row(row)
    return {
        key = tostring(row.key),
        value = is_secret and "" or tostring(row.value or ""),
        use_secret = is_secret,
        secret = is_secret and tostring(row.secret_name or "") or "",
    }
end

-- As linhas cruas do escopo (as de format.env_json_with_comments),
-- decodificadas.
local function raw_rows(scope: Kinds.EnvScope): { any }
    local ok, rows = Helpers.decode_list(State.env_rows_raw[scope])
    if ok and type(rows) == "table" then
        return rows
    end
    return {}
end

-- A linha crua da variável `key` (nil se ela não existe mais).
function M.row(scope: Kinds.EnvScope, key: string): any?
    for _, row in ipairs(raw_rows(scope)) do
        if row.kind ~= "comment" and row.key == key then
            return row
        end
    end
    return nil
end

-- Publica a lista do escopo no store: as linhas cruas e a lista de secrets do
-- select. Com `rows_json`, troca antes as linhas cruas (é o que
-- stream/services/projects chamam); sem, só reaplica as opções. O que se
-- digita numa linha é do ViewModel dela (components/env_row.vm.luau), não
-- daqui.
function M.publish(scope: Kinds.EnvScope, rows_json: string?): ()
    if rows_json ~= nil then
        State.env_rows_raw[scope] = rows_json
    end
    local options = State.env_secret_options[scope] or {}
    local known: { [string]: boolean } = {}
    for _, option in ipairs(options) do
        known[option.name] = true
    end
    local all_options = table.clone(options)
    local rows = raw_rows(scope)
    for _, row in ipairs(rows) do
        -- Um secret que a variável usa mas que sumiu continua na lista,
        -- marcado, para a pessoa ver o que está gravado.
        local secret = M.saved_state(row).secret
        if row.kind ~= "comment" and secret ~= "" and not known[secret] then
            known[secret] = true
            table.insert(all_options, {
                name = secret,
                label = secret .. i18n.tr(" (não encontrado)"),
            })
        end
    end
    publish_lists(
        scope,
        Util.encode_array(rows),
        Util.encode_array(all_options)
    )
end

-- Os secrets que uma variável do escopo pode usar ({name, label}); republica a
-- lista.
function M.set_secret_options(scope: Kinds.EnvScope, options: { any }): ()
    State.env_secret_options[scope] = options
    M.publish(scope)
end

return M
