--!strict
--!nolint FunctionUnused
-- domain/remote_network.luau — o Model da rede entre servidores
-- (docs/plano-rede-entre-servidores.md): os servidores rustploy cadastrados
-- neste daemon e o que se sabe de cada um (projetos e serviços, buscados
-- pelo RemoteRpc quando a pessoa abre o servidor). O daemon guarda o token e
-- fala com o outro lado; o cliente nunca vê o token nem o valor de uma chave
-- copiada entre os servidores. Confirmações e toasts ficam nos handlers
-- (handlers/network/).

local Protocol = require("../types/protocol")
local State = require("../infra/state")

local M = {}

export type Contents = {
    projects: { Protocol.Project },
    services: { [string]: { Protocol.Service } },
    -- Os itens da Infra de lá (InfraList); nil se o servidor não respondeu.
    infra: { Protocol.InfraItem }?,
    error: string,
}

local servers: { Protocol.RemoteServer } = {}
local contents: { [string]: Contents } = {}
-- Se alguma lista já chegou nesta janela (cada janela tem memória própria).
local fetched = false

function M.is_fetched(): boolean
    return fetched
end

function M.servers(): { Protocol.RemoteServer }
    return servers
end

function M.contents(): { [string]: Contents }
    return contents
end

function M.server(id: string): Protocol.RemoteServer?
    for _, server in ipairs(servers) do
        if server.id == id then
            return server
        end
    end
    return nil
end

--- O serviço remoto já buscado, com o projeto dele.
function M.service(
    server_id: string,
    service_id: string
): (Protocol.Service?, Protocol.Project?)
    local known = contents[server_id]
    if not known then
        return nil, nil
    end
    for _, project in ipairs(known.projects) do
        for _, record in ipairs(known.services[project.id] or {}) do
            if record.id == service_id then
                return record, project
            end
        end
    end
    return nil, nil
end

--- Um Command qualquer no daemon local; `(resposta, nil)` ou `(nil, erro)`.
--- A variante sem dados (a string "Ok") vira `{ Ok = true }`.
function M.call(
    command: Protocol.Command,
    signal: AbortController?
): (Protocol.ResponseFields?, string?)
    local api = State.api
    if not api then
        return nil, i18n.tr("sem conexão com o daemon")
    end
    local ok, response = api:rpc_checked(command, signal)
    if not ok then
        return nil, tostring(response)
    end
    if type(response) == "string" then
        local fields: { [string]: boolean } = { [response] = true }
        return (fields :: unknown) :: Protocol.ResponseFields, nil
    end
    if type(response) ~= "table" then
        return nil, i18n.tr("resposta inválida do daemon")
    end
    return (response :: unknown) :: Protocol.ResponseFields, nil
end

--- Um Command no servidor remoto, pelo daemon local (Command::RemoteRpc). O
--- daemon só repassa o que a allowlist permite.
function M.rpc(
    server_id: string,
    command: Protocol.Command,
    signal: AbortController?
): (Protocol.ResponseFields?, string?)
    return M.call({
        RemoteRpc = { remote_server_id = server_id, command = command },
    }, signal)
end

--- Busca a lista de servidores (Command::RemoteServerList).
function M.refresh_servers(signal: AbortController?): string?
    local response, problem = M.call("RemoteServerList", signal)
    if not response then
        return problem
    end
    servers = response.RemoteServers or {}
    fetched = true
    local kept: { [string]: Contents } = {}
    for _, server in ipairs(servers) do
        kept[server.id] = contents[server.id]
    end
    contents = kept
    return nil
end

local function replace_server(server: Protocol.RemoteServer): ()
    for position, known in ipairs(servers) do
        if known.id == server.id then
            servers[position] = server
            return
        end
    end
    table.insert(servers, server)
end

--- Cadastra (sem `id`) ou renomeia (com `id`) um servidor.
function M.save(
    id: string?,
    name: string?,
    access_key: string?
): (Protocol.RemoteServer?, string?)
    local response, problem = M.call {
        RemoteServerSave = { id = id, name = name, access_key = access_key },
    }
    local server = response and response.RemoteServer
    if not server then
        return nil, problem or i18n.tr("resposta inválida do daemon")
    end
    replace_server(server)
    return server, nil
end

--- Testa de novo a conexão e grava o estado (Command::RemoteServerTest).
function M.test(id: string): (Protocol.RemoteServer?, string?)
    local response, problem = M.call { RemoteServerTest = { id = id } }
    local server = response and response.RemoteServer
    if not server then
        return nil, problem or i18n.tr("resposta inválida do daemon")
    end
    replace_server(server)
    return server, nil
end

function M.delete(id: string): string?
    local response, problem = M.call { RemoteServerDelete = { id = id } }
    if not response then
        return problem
    end
    local kept = {}
    for _, server in ipairs(servers) do
        if server.id ~= id then
            table.insert(kept, server)
        end
    end
    servers = kept
    contents[id] = nil
    return nil
end

--- Os projetos e serviços do servidor remoto: um ProjectList e um
--- ServiceList por projeto, pelo RemoteRpc. Uma falha fica guardada (a pasta
--- mostra o motivo) e o que já se sabia continua.
function M.load(server_id: string): string?
    local listed, problem = M.rpc(server_id, "ProjectList")
    if not listed then
        local known = contents[server_id]
        contents[server_id] = {
            projects = if known then known.projects else {},
            services = if known then known.services else {},
            infra = if known then known.infra else nil,
            error = problem or "",
        }
        return problem
    end
    local loaded: Contents = {
        projects = listed.Projects or {},
        services = {},
        error = "",
    }
    for _, project in ipairs(loaded.projects) do
        local response, failure =
            M.rpc(server_id, { ServiceList = { project_id = project.id } })
        if response then
            loaded.services[project.id] = response.Services or {}
        elseif loaded.error == "" then
            loaded.error = failure or ""
        end
    end
    -- A pasta Infra de lá. Um servidor que não responde ao InfraList só fica
    -- sem ela (não é erro do servidor).
    local infra = M.rpc(server_id, "InfraList")
    loaded.infra = if infra then infra.Infra or {} else nil
    contents[server_id] = loaded
    return if loaded.error ~= "" then loaded.error else nil
end

function M.is_loaded(server_id: string): boolean
    return contents[server_id] ~= nil
end

-- Para os testes: começa do zero.
function M.reset(): ()
    servers = {}
    contents = {}
    fetched = false
end

return M
