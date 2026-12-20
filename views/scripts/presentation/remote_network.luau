--!strict
-- presentation/remote_network.luau — os textos da rede entre servidores
-- (docs/plano-rede-entre-servidores.md): a linha de um servidor na aba
-- Settings → Servidores, o endereço de um remote link e a linha de cada
-- remote link na aba Avançado do serviço. Função pura dos dados.

local Protocol = require("../types/protocol")
local Tree = require("./explorer_tree")

local M = {}

export type ServerRow = {
    id: string,
    name: string,
    address: string,
    status: string,
    tone: string,
    version: string,
    checked: string,
    error: string,
}

export type LinkRow = {
    key: string,
    server_id: string,
    service_id: string,
    title: string,
    endpoint: string,
    vars: string,
    secret: string,
}

local SUFFIXES = { "URL", "HOST", "PORT", "API_KEY" }

function M.server_row(server: Protocol.RemoteServer): ServerRow
    local status, tone = Tree.remote_status(server)
    return {
        id = server.id,
        name = server.name,
        address = server.address,
        status = status,
        tone = tone,
        version = server.daemon_version or "",
        checked = server.last_checked_at or i18n.tr("nunca"),
        error = server.last_error or "",
    }
end

--- `https://api.exemplo.com` ou `http://10.0.0.5:8080`: a porta padrão do
--- esquema não aparece.
function M.endpoint_label(endpoint: Protocol.RemoteEndpoint?): string
    if not endpoint then
        return ""
    end
    local secure = endpoint.kind ~= "PlainHostPort"
    local default_port = if secure then 443 else 80
    local port = if endpoint.port ~= 0
            and endpoint.port ~= default_port
        then ":" .. tostring(endpoint.port)
        else ""
    return (if secure then "https://" else "http://") .. endpoint.host .. port
end

--- O tipo do endereço, para a escolha no formulário.
function M.endpoint_kind_label(endpoint: Protocol.RemoteEndpoint): string
    if endpoint.kind == "HttpsDomain" then
        return i18n.tr("domínio HTTPS")
    elseif endpoint.kind == "HttpsHostPort" then
        return i18n.tr("porta com TLS")
    end
    return i18n.tr("em claro (rede privada)")
end

--- O nome de cada variável que o remote link entrega: o prefixo e o sufixo,
--- ou o nome trocado em `env_names` (vazio = não entrega).
function M.env_names(link: Protocol.RemoteLink): { string }
    local names: { string } = {}
    local renamed = link.env_names or {}
    local prefix: string = (string.gsub(link.env_prefix, "_+$", ""))
    for _, suffix in ipairs(SUFFIXES) do
        local chosen = renamed[suffix]
        local without_key = suffix == "API_KEY"
            and (link.secret_name or "") == ""
        if without_key then
            continue
        elseif chosen == nil then
            table.insert(
                names,
                if prefix == "" then suffix else prefix .. "_" .. suffix
            )
        elseif chosen ~= "" then
            table.insert(names, chosen)
        end
    end
    return names
end

function M.link_rows(
    links: { Protocol.RemoteLink },
    servers: { Protocol.RemoteServer }
): { LinkRow }
    local server_names: { [string]: string } = {}
    for _, server in ipairs(servers) do
        server_names[server.id] = server.name
    end
    local rows: { LinkRow } = json.array({})
    for _, link in ipairs(links) do
        local server_name = server_names[link.remote_server_id]
            or link.remote_server_id
        local service_name = link.remote_service_name or link.remote_service_id
        table.insert(rows, {
            key = link.remote_server_id .. "|" .. link.remote_service_id,
            server_id = link.remote_server_id,
            service_id = link.remote_service_id,
            title = service_name .. " @ " .. server_name,
            endpoint = M.endpoint_label(link.endpoint),
            vars = table.concat(M.env_names(link), ", "),
            secret = if (link.secret_name or "") ~= ""
                then i18n.tr("chave ")
                    .. (link.secret_name or "")
                    .. (
                        if link.last_fingerprint
                            then " · " .. link.last_fingerprint
                            else ""
                    )
                else "",
        })
    end
    return rows
end

return M
