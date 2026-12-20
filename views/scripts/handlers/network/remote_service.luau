--!strict
--!nolint FunctionUnused
-- handlers/network/remote_service.luau — o painel do serviço de outro
-- servidor, aberto na pasta Rede do Explorador
-- (docs/plano-rede-entre-servidores.md): publica no store `network` o que o
-- último ServiceList remoto trouxe e os projetos e serviços daqui para as
-- ações. As ações (deployar lá, exportar para cá, conectar) ficam em
-- network.luau; este módulo não chama o Explorador, para o detalhe dele
-- poder chamá-lo sem ciclo.

local Protocol = require("../../types/protocol")
local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local RemoteNetwork = require("../../domain/remote_network")
local Util = require("../../presentation/util")

local M = {}

type Pair = { label: string, value: string }

local function service_pairs(record: Protocol.Service): { Pair }
    local spec = record.spec
    local pairs_out: { Pair } = json.array({})
    for _, route in ipairs(spec.domains or {}) do
        table.insert(pairs_out, {
            label = i18n.tr("Domínio"),
            value = (if route.tls == false then "http://" else "https://")
                .. route.domain,
        })
    end
    if spec.host_port then
        table.insert(pairs_out, {
            label = i18n.tr("Porta do host"),
            value = tostring(spec.host_port) .. " → " .. tostring(spec.port),
        })
    end
    for _, route in ipairs(spec.tcp_ports or {}) do
        table.insert(pairs_out, {
            label = i18n.tr("Porta do host"),
            value = tostring(route.host_port)
                .. (if route.tls then " (TLS)" else ""),
        })
    end
    return pairs_out
end

local function local_projects(): { { id: string, name: string } }
    local out = json.array({})
    local snap = State.snap
    for _, project in ipairs(if snap then snap.projects else {}) do
        table.insert(out, { id = project.id, name = project.name })
    end
    return out
end

local function local_services(
    project_id: string
): { { id: string, name: string } }
    local out = json.array({})
    local snap = State.snap
    for _, entry in ipairs(if snap then snap.services else {}) do
        local record = entry.service
        if record.spec.project_id == project_id then
            table.insert(out, { id = record.id, name = record.spec.name })
        end
    end
    return out
end

--- O painel do serviço remoto (ExplorerRemoteService): o que o último
--- ServiceList trouxe. Nada é buscado de novo aqui.
function M.show_service(server_id: string, service_id: string): ()
    local record, project = RemoteNetwork.service(server_id, service_id)
    local server = RemoteNetwork.server(server_id)
    if not record or not server then
        return
    end
    local status, _ = Util.status_label_color(record.status)
    local projects = local_projects()
    local chosen_project = Stores.network.network_local_project_id or ""
    local still_there = false
    for _, entry in ipairs(projects) do
        still_there = still_there or entry.id == chosen_project
    end
    if not still_there then
        chosen_project = if projects[1] then projects[1].id else ""
    end
    local addresses = service_pairs(record)
    local reachable = server.last_status == nil
        or server.last_status == "Reachable"
    Stores.network.set {
        network_server_id = server_id,
        network_service_id = service_id,
        network_project_id = if project then project.id else "",
        network_server_name = server.name,
        network_project_name = if project then project.name else "",
        network_service_name = record.spec.name,
        network_service_type = record.spec.product or i18n.tr("serviço"),
        network_service_status = status,
        network_service_tone = Util.status_kind(record.status),
        network_service_pairs = addresses,
        network_has_addresses = #addresses > 0,
        network_server_warning = if reachable
            then ""
            else i18n.tr(
                "Este servidor não respondeu na última verificação: o que "
                    .. "aparece pode estar velho. Teste de novo em Settings "
                    .. "→ Servidores."
            ),
        -- O `select` lê as opções como texto JSON.
        network_local_projects = json.encode(projects),
        network_local_project_id = chosen_project,
        network_local_services = json.encode(local_services(chosen_project)),
        network_local_service_id = "",
        network_message = "",
    }
end

function M.pick_local_project(project_id: string): ()
    Stores.network.set {
        network_local_project_id = project_id,
        network_local_services = json.encode(local_services(project_id)),
        network_local_service_id = "",
    }
end

return M
