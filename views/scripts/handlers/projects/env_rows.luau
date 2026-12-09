--!strict
-- handlers/projects/env_rows.luau — a linha de variável editável no lugar, na aba
-- Variáveis do projeto (shell/project_env.component.gv), na Environment do
-- serviço (service/environment.component.gv) e no painel das envs de um job
-- (components/job_env_panel.component.gv, que também roda dentro da janela
-- Novo/Editar job — por isso este módulo só depende de State, que é uma tabela
-- pura). A webui tem o mesmo desenho em webui/env_rows.js.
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

local State = require("../../infra/state")
local Helpers = require("../../support/helpers")
local Util = require("../../presentation/util")

local M = {}

export type Draft = {
    key: string,
    value: string,
    use_secret: boolean,
    secret: string,
}

-- Chave do ctx que o ForEach de cada escopo lê, e a da lista de secrets do
-- select.
local LIST_KEY: { [string]: string } = {
    project = "project_env",
    service = "service_env",
    job = "job_env",
}
local OPTIONS_KEY: { [string]: string } = {
    project = "project_env_secret_options",
    service = "service_env_secret_options",
    job = "job_env_secret_options",
}

local function is_secret_row(row: any): boolean
    return row.kind == "secret"
end

-- O que está gravado, na forma do rascunho (o formulário da linha).
function M.saved_state(row: any): Draft
    local is_secret = is_secret_row(row)
    return {
        key = tostring(row.key),
        value = is_secret and "" or tostring(row.value or ""),
        use_secret = is_secret,
        secret = is_secret and tostring(row.secret_name or "") or "",
    }
end

-- As linhas cruas do escopo (as de format.env_json_with_comments),
-- decodificadas.
local function raw_rows(scope: string): { any }
    local ok, rows = Helpers.decode_list(State.env_rows_raw[scope])
    if ok and type(rows) == "table" then
        return rows
    end
    return {}
end

-- A linha crua da variável `key` (nil se ela não existe mais).
function M.row(scope: string, key: string): any?
    for _, row in ipairs(raw_rows(scope)) do
        if row.kind ~= "comment" and row.key == key then
            return row
        end
    end
    return nil
end

-- O que mudou em relação ao gravado: a chave nova (ou nil) e o EnvVarValue
-- novo (ou nil).
function M.changes(row: any, state: Draft): (string?, any?)
    local key = Helpers.trim(state.key)
    local rename_to: string? = nil
    if key ~= row.key then
        rename_to = key
    end
    local new_value: any = nil
    if state.use_secret then
        if not is_secret_row(row) or state.secret ~= row.secret_name then
            new_value = { Secret = state.secret }
        end
    elseif is_secret_row(row) or state.value ~= tostring(row.value or "") then
        new_value = { Plain = state.value }
    end
    return rename_to, new_value
end

-- Publica a lista do escopo no ctx: as linhas cruas e a lista de secrets do
-- select. Com `rows_json`, troca antes as linhas cruas (é o que
-- stream/services/projects chamam); sem, só reaplica as opções. O que se digita
-- numa linha é do ViewModel dela (components/env_row.vm.luau), não daqui.
function M.publish(scope: string, rows_json: string?): ()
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
    ctx[OPTIONS_KEY[scope]] = Util.encode_array(all_options)
    ctx[LIST_KEY[scope]] = Util.encode_array(rows)
end

-- Os secrets que uma variável do escopo pode usar ({name, label}); republica a
-- lista.
function M.set_secret_options(scope: string, options: { any }): ()
    State.env_secret_options[scope] = options
    M.publish(scope)
end

-- Antes do OK gravar: recusa chave inválida e "usar secret" sem secret
-- escolhido, e pede confirmação listando o que muda. `footer` fecha a mensagem
-- ("Vale no próximo deploy.").
function M.confirm_save(
    key: string,
    row: any,
    rename_to: string?,
    new_value: any?,
    footer: string
): boolean
    if rename_to ~= nil and not Helpers.valid_env_key(rename_to) then
        toast {
            message = i18n.tr('Nome inválido: "')
                .. rename_to
                .. i18n.tr(
                    '" — use letras, dígitos e _, sem começar por dígito'
                ),
            kind = "error",
        }
        return false
    end
    if
        new_value ~= nil
        and new_value.Secret ~= nil
        and new_value.Secret == ""
    then
        toast { message = i18n.tr("escolha um secret"), kind = "warning" }
        return false
    end
    local lines = {}
    if new_value ~= nil and new_value.Secret ~= nil then
        table.insert(
            lines,
            i18n.tr('passa a usar o secret "') .. new_value.Secret .. '"'
        )
    elseif new_value ~= nil and row.kind == "secret" then
        table.insert(
            lines,
            i18n.tr('deixa de usar o secret "')
                .. tostring(row.secret_name)
                .. i18n.tr('" e passa a ter o valor digitado')
        )
    elseif new_value ~= nil then
        table.insert(lines, i18n.tr("o valor muda para o que foi digitado"))
    end
    if rename_to ~= nil then
        table.insert(
            lines,
            i18n.tr('a chave muda de "')
                .. key
                .. i18n.tr('" para "')
                .. rename_to
                .. '"'
        )
    end
    return confirm {
        title = i18n.tr("Salvar a variável?"),
        message = '"'
            .. key
            .. '":\n\n• '
            .. table.concat(lines, "\n• ")
            .. "\n\n"
            .. footer,
        confirm_label = i18n.tr("Salvar"),
    }
end

return M
