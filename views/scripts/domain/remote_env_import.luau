--!strict
-- domain/remote_env_import.luau — "Importar de outro servidor"
-- (docs/plano-importar-env-e-secrets-entre-servidores.md): as contas puras do
-- assistente. A prévia do daemon (RemoteEnvImportPlan) vira linhas com caixa
-- de marcar; marcar uma variável que aponta para um secret marca o secret
-- junto (sem ele a variável não serve no deploy); o resultado
-- (RemoteEnvImported) vira um resumo. Quem fala com o daemon é o ViewModel
-- (components/remote_env_import).

local Protocol = require("../types/protocol")

local M = {}

export type VariableRow = {
    key: string,
    -- O valor como aparece: o texto, ou "secret: NOME".
    value_label: string,
    -- O secret para onde a variável aponta ("" = texto).
    secret: string,
    here_label: string,
    chosen: boolean,
}

export type SecretRow = {
    name: string,
    scope_label: string,
    here_label: string,
    chosen: boolean,
}

local function here_label(here: Protocol.RemoteEnvHere): string
    if here == "same" then
        return i18n.tr("já existe aqui, igual")
    elseif here == "different" then
        return i18n.tr("já existe aqui, com outro valor")
    end
    return ""
end

function M.variable_rows(plan: Protocol.RemoteEnvImportPlan): { VariableRow }
    local rows: { VariableRow } = {}
    for _, variable in ipairs(plan.variables or {}) do
        local value = variable.value
        local secret = ""
        local label = ""
        if type(value) == "table" and value.Secret ~= nil then
            secret = value.Secret
            label = "secret: " .. secret
        elseif type(value) == "table" and value.Plain ~= nil then
            label = value.Plain
        end
        table.insert(rows, {
            key = variable.key,
            value_label = label,
            secret = secret,
            here_label = here_label(variable.here),
            chosen = false,
        })
    end
    return rows
end

function M.secret_rows(plan: Protocol.RemoteEnvImportPlan): { SecretRow }
    local rows: { SecretRow } = {}
    for _, secret in ipairs(plan.secrets or {}) do
        table.insert(rows, {
            name = secret.name,
            scope_label = if secret.source_scope == "service"
                then i18n.tr("do serviço")
                else i18n.tr("do projeto"),
            here_label = if secret.exists_here
                then i18n.tr("já existe aqui")
                else "",
            chosen = false,
        })
    end
    return rows
end

--- Marca ou desmarca uma variável. Marcar uma que aponta para um secret da
--- origem marca o secret junto; desmarcar não mexe no secret (ele pode servir
--- a outra variável).
function M.toggle_variable(
    variables: { VariableRow },
    secrets: { SecretRow },
    key: string,
    chosen: boolean
): ()
    for _, row in ipairs(variables) do
        if row.key == key then
            row.chosen = chosen
            if chosen and row.secret ~= "" then
                for _, secret in ipairs(secrets) do
                    if secret.name == row.secret then
                        secret.chosen = true
                    end
                end
            end
        end
    end
end

function M.toggle_secret(
    secrets: { SecretRow },
    name: string,
    chosen: boolean
): ()
    for _, row in ipairs(secrets) do
        if row.name == name then
            row.chosen = chosen
        end
    end
end

--- Marca (ou desmarca) tudo das duas listas.
function M.toggle_all(
    variables: { VariableRow },
    secrets: { SecretRow },
    chosen: boolean
): ()
    for _, row in ipairs(variables) do
        row.chosen = chosen
    end
    for _, row in ipairs(secrets) do
        row.chosen = chosen
    end
end

function M.chosen_keys(variables: { VariableRow }): { string }
    local keys: { string } = {}
    for _, row in ipairs(variables) do
        if row.chosen then
            table.insert(keys, row.key)
        end
    end
    return keys
end

function M.chosen_secrets(secrets: { SecretRow }): { string }
    local names: { string } = {}
    for _, row in ipairs(secrets) do
        if row.chosen then
            table.insert(names, row.name)
        end
    end
    return names
end

--- Se alguma escolhida já existe aqui com outro valor (ou, secret, já
--- existe): só então "substituir" faz diferença e pede confirmação.
function M.would_replace(
    variables: { VariableRow },
    secrets: { SecretRow }
): boolean
    for _, row in ipairs(variables) do
        if row.chosen and row.here_label == here_label("different") then
            return true
        end
    end
    for _, row in ipairs(secrets) do
        if row.chosen and row.here_label ~= "" then
            return true
        end
    end
    return false
end

function M.location(
    server_id: string?,
    project_id: string,
    service_id: string?
): Protocol.RemoteSecretLocation
    local location: Protocol.RemoteSecretLocation = { project_id = project_id }
    if server_id and server_id ~= "" then
        location.remote_server_id = server_id
    end
    if service_id and service_id ~= "" then
        location.service_id = service_id
    end
    return location
end

local OUTCOME_LABEL: { [string]: string } = {
    imported = "importado",
    replaced = "substituído",
    kept = "mantido como estava",
    failed = "falhou",
}

--- Uma linha por item do resultado, e quantos falharam.
function M.result_lines(
    items: { Protocol.RemoteEnvImportItem }
): ({ string }, number)
    local lines: { string } = {}
    local failed = 0
    for _, entry in ipairs(items) do
        local kind = if entry.kind == "secret"
            then i18n.tr("secret")
            else i18n.tr("variável")
        local line = kind
            .. " "
            .. entry.name
            .. ": "
            .. i18n.tr(OUTCOME_LABEL[entry.outcome] or entry.outcome)
        if entry.error and entry.error ~= "" then
            line ..= " (" .. entry.error .. ")"
        end
        if entry.outcome == "failed" then
            failed += 1
        end
        table.insert(lines, line)
    end
    return lines, failed
end

return M
