--!strict
-- handlers/shell/explorer_remote.luau — o que o Explorador faz com um projeto
-- ou serviço de OUTRO servidor (a pasta Rede), além de olhar:
--
-- * Propriedades: um diálogo parecido com o de um projeto daqui, com o
--   resumo, as variáveis e os secrets (só leitura) e o botão "Importar…";
-- * o assistente "Importar de outro servidor" (Arquivo → Importar…), que
--   também abre a partir das Propriedades, já com a origem e o que foi
--   marcado.
--
-- Plano: docs/plano-importar-env-e-secrets-entre-servidores.md.

local Protocol = require("../../types/protocol")
local Stores = require("../../infra/screen_stores")
local RemoteNetwork = require("../../domain/remote_network")
local Tree = require("../../presentation/explorer_tree")
local ExplorerApi = require("explorer_api")

local M = {}

type Pair = { label: string, value: string }
type VariableRow = { key: string, value_label: string, chosen: boolean }
type SecretRow = { name: string, chosen: boolean }

--- A origem e o que já foi marcado, para o assistente (a mesma forma que o
--- ViewModel dele lê).
export type Seed = {
    server_id: string,
    project_id: string,
    service_id: string,
    variables: { string },
    secrets: { string },
}

-- Uma variável de lá como o diálogo a mostra (o valor de um secret não existe
-- aqui: só o nome dele).
local function value_label(value: Protocol.EnvVarValue): string
    if value.Secret then
        return "secret: " .. value.Secret
    end
    return value.Plain or ""
end

local function variables_of(node: Tree.Node): { Protocol.EnvVar }
    local known = RemoteNetwork.contents()[node.server_ref]
    if not known then
        return {}
    end
    if node.kind == "remote_service" then
        local record = RemoteNetwork.service(node.server_ref, node.ref)
        return if record then record.spec.env_vars or {} else {}
    end
    for _, project in ipairs(known.projects) do
        if project.id == node.ref then
            return project.env_vars or {}
        end
    end
    return {}
end

local function project_id_of(node: Tree.Node): string
    if node.kind == "remote_project" then
        return node.ref
    end
    local _, project = RemoteNetwork.service(node.server_ref, node.ref)
    return if project then project.id else ""
end

local function secret_names(node: Tree.Node): { string }
    local project_id = project_id_of(node)
    if project_id == "" then
        return {}
    end
    local response = RemoteNetwork.rpc(node.server_ref, {
        SecretList = {
            project_id = project_id,
            service_id = if node.kind == "remote_service"
                then node.ref
                else nil,
        },
    })
    local names: { string } = {}
    for _, name in ipairs(response and response.SecretNames or {}) do
        table.insert(names, name)
    end
    table.sort(names)
    return names
end

local function summary(node: Tree.Node, variables: number, secrets: number)
    local server = RemoteNetwork.server(node.server_ref)
    local out: { Pair } = {
        {
            label = i18n.tr("Servidor"),
            value = if server then server.name else node.server_ref,
        },
        { label = i18n.tr("Variáveis"), value = tostring(variables) },
        { label = "Secrets", value = tostring(secrets) },
    }
    if node.kind == "remote_project" then
        table.insert(out, {
            label = i18n.tr("Serviços"),
            value = tostring(#node.children),
        })
    end
    return out
end

local function publish_rows(
    variables: { VariableRow },
    secrets: { SecretRow }
)
    Stores.explorer.set {
        explorer_remote_vars = json.array(variables),
        explorer_remote_secrets = json.array(secrets),
        explorer_remote_vars_empty = #variables == 0,
        explorer_remote_secrets_empty = #secrets == 0,
    }
end

--- Propriedades de um projeto ou serviço de outro servidor.
function M.open_properties(node: Tree.Node): ()
    local rows = {}
    for _, env_var in ipairs(variables_of(node)) do
        table.insert(rows, {
            key = env_var.key,
            value_label = value_label(env_var.value),
            chosen = false,
        })
    end
    local names = {}
    for _, name in ipairs(secret_names(node)) do
        table.insert(names, { name = name, chosen = false })
    end
    publish_rows(rows, names)
    Stores.explorer.set {
        explorer_remote_properties = node.path,
        explorer_remote_name = node.name,
        explorer_remote_kind = node.type_label,
        explorer_remote_tab = "general",
        explorer_remote_summary = json.array(summary(node, #rows, #names)),
    }
end

function M.close_properties(): ()
    Stores.explorer.set { explorer_remote_properties = "" }
end

function M.tab(name: string): ()
    Stores.explorer.set { explorer_remote_tab = name }
end

local function current_rows(): ({ VariableRow }, { SecretRow })
    local variables = (Stores.explorer.explorer_remote_vars :: unknown)
    local secrets = (Stores.explorer.explorer_remote_secrets :: unknown)
    return variables :: { VariableRow }, secrets :: { SecretRow }
end

function M.toggle_variable(key: string, value: boolean | string): ()
    local variables, secrets = current_rows()
    local chosen = value == true or value == "true"
    for _, row in ipairs(variables) do
        if row.key == key then
            row.chosen = chosen
        end
    end
    publish_rows(variables, secrets)
end

function M.toggle_secret(name: string, value: boolean | string): ()
    local variables, secrets = current_rows()
    local chosen = value == true or value == "true"
    for _, row in ipairs(secrets) do
        if row.name == name then
            row.chosen = chosen
        end
    end
    publish_rows(variables, secrets)
end

function M.choose_all(chosen: boolean): ()
    local variables, secrets = current_rows()
    for _, row in ipairs(variables) do
        row.chosen = chosen
    end
    for _, row in ipairs(secrets) do
        row.chosen = chosen
    end
    publish_rows(variables, secrets)
end

--- O assistente. `seed` é a origem e o que já foi marcado (das
--- Propriedades); sem ele, começa em "De onde".
function M.open_import(seed: Seed?): ()
    Stores.explorer.set {
        explorer_import_seed = if seed then json.encode(seed) else "",
        explorer_import_session = Stores.explorer.explorer_import_session + 1,
        explorer_import = true,
    }
end

--- "Importar…" nas Propriedades: fecha o diálogo e abre o assistente com a
--- origem e o que estava marcado (nada marcado = tudo fica para escolher).
function M.import_from_properties(node: Tree.Node): ()
    local variables, secrets = current_rows()
    local chosen_variables, chosen_secrets = {}, {}
    for _, row in ipairs(variables) do
        if row.chosen then
            table.insert(chosen_variables, row.key)
        end
    end
    for _, row in ipairs(secrets) do
        if row.chosen then
            table.insert(chosen_secrets, row.name)
        end
    end
    local project_id = project_id_of(node)
    M.close_properties()
    M.open_import {
        server_id = node.server_ref,
        project_id = project_id,
        service_id = if node.kind == "remote_service" then node.ref else "*",
        variables = chosen_variables,
        secrets = chosen_secrets,
    }
end

--- O botão "Importar…" das Propriedades abertas.
function M.import_selected(): ()
    local path = Stores.explorer.explorer_remote_properties
    local node = ExplorerApi.get().node(path)
    if node then
        M.import_from_properties(node)
    end
end

function M.close_import(): ()
    Stores.explorer.set { explorer_import = false, explorer_import_seed = "" }
end

return M
