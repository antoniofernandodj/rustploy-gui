--!strict
--!nolint FunctionUnused
-- handlers/network/remote_links.luau — "Conectar serviço remoto", na aba
-- Avançado do serviço (docs/plano-rede-entre-servidores.md): escolher o
-- serviço de outro servidor, o endereço e as variáveis, copiar a chave
-- entre os servidores (RemoteSecretCopy: o valor não passa pelo cliente,
-- só a impressão digital) e gravar o remote link (RemoteLinkSet). O deploy
-- deste serviço passa a receber PREFIXO_URL, _HOST, _PORT e _API_KEY.

local Protocol = require("../../types/protocol")
local Stores = require("../../infra/screen_stores")
local Helpers = require("../../support/helpers")
local RemoteNetwork = require("../../domain/remote_network")
local Presentation = require("../../presentation/remote_network")

local M = {}

type Option = { id: string, name: string }
type Form = ServiceRemoteLinksVm

-- A última prévia do daemon: o vínculo montado e os endereços possíveis.
local plan: Protocol.RemoteLinkPlan? = nil

local function services()
    return require("../services/services")
end

local function this_service(): string
    return Stores.selection_service.selected_service or ""
end

function M.server_options(): { Option }
    local out = json.array({})
    for _, server in ipairs(RemoteNetwork.servers()) do
        table.insert(out, { id = server.id, name = server.name })
    end
    return out
end

local function project_options(server_id: string): { Option }
    local out = json.array({})
    local known = RemoteNetwork.contents()[server_id]
    for _, project in ipairs(known and known.projects or {}) do
        table.insert(out, { id = project.id, name = project.name })
    end
    return out
end

local function service_options(
    server_id: string,
    project_id: string
): { Option }
    local out = json.array({})
    local known = RemoteNetwork.contents()[server_id]
    for _, record in ipairs(known and known.services[project_id] or {}) do
        table.insert(out, { id = record.id, name = record.spec.name })
    end
    return out
end

local function forget_plan(form: Form): ()
    plan = nil
    form.plan_ready = false
    form.endpoint_options = "[]"
    form.endpoint_id = ""
    form.preview_rows = "[]"
    form.warnings = ""
    form.steps = ""
end

--- Busca de novo a lista de servidores (o botão sob o formulário vazio).
function M.refresh_servers(form: Form): ()
    local problem = RemoteNetwork.refresh_servers()
    if problem then
        toast { message = problem, kind = "error" }
    end
    form.server_options = json.encode(M.server_options())
end

--- Volta ao começo, com a lista de servidores que o Explorador ou o
--- Settings já buscaram (abrir a aba não chama a rede). Se a pasta Rede
--- deixou um remoto escolhido (Conectar a serviço local), já o aponta.
function M.start(form: Form): ()
    form.server_options = json.encode(M.server_options())
    local prefill = Stores.remote_link_prefill.remote_link_prefill or ""
    if prefill == "" then
        return
    end
    Stores.remote_link_prefill.set { remote_link_prefill = "" }
    local parts = string.split(prefill, "|")
    M.pick_server(form, parts[1] or "")
    M.pick_project(form, parts[2] or "")
    M.pick_service(form, parts[3] or "")
end

function M.pick_server(form: Form, server_id: string): ()
    form.server_id = server_id
    form.project_id = ""
    form.remote_service_id = ""
    form.service_options = "[]"
    forget_plan(form)
    if server_id == "" then
        form.project_options = "[]"
        return
    end
    if not RemoteNetwork.is_loaded(server_id) then
        local problem = RemoteNetwork.load(server_id)
        if problem then
            toast { message = problem, kind = "warning" }
        end
    end
    form.project_options = json.encode(project_options(server_id))
end

function M.pick_project(form: Form, project_id: string): ()
    form.project_id = project_id
    form.remote_service_id = ""
    forget_plan(form)
    form.service_options =
        json.encode(service_options(form.server_id, project_id))
end

function M.pick_service(form: Form, service_id: string): ()
    form.remote_service_id = service_id
    forget_plan(form)
    if service_id ~= "" then
        M.preview(form)
    end
end

local function chosen_endpoint(form: Form): Protocol.RemoteEndpoint?
    if not plan then
        return nil
    end
    local position = tonumber(form.endpoint_id)
    if position and plan.endpoint_options[position] then
        return plan.endpoint_options[position]
    end
    return plan.link.endpoint
end

local function show_plan(form: Form, shown: Protocol.RemoteLinkPlan): ()
    plan = shown
    local options = json.array({})
    local chosen = ""
    for position, endpoint in ipairs(shown.endpoint_options) do
        table.insert(options, {
            id = tostring(position),
            name = Presentation.endpoint_kind_label(endpoint)
                .. " · "
                .. Presentation.endpoint_label(endpoint),
        })
        local same = endpoint.kind == shown.link.endpoint.kind
            and endpoint.host == shown.link.endpoint.host
            and endpoint.port == shown.link.endpoint.port
        if same and chosen == "" then
            chosen = tostring(position)
        end
    end
    form.endpoint_options = json.encode(options)
    form.endpoint_id = chosen
    if Helpers.trim(form.env_prefix) == "" then
        form.env_prefix = shown.link.env_prefix
    end
    if Helpers.trim(form.secret_name) == "" then
        form.secret_name = shown.link.secret_name or ""
    end
    local rows = json.array({})
    for _, entry in ipairs(shown.env) do
        table.insert(rows, {
            name = entry.name,
            value = if entry.secret_name
                then i18n.tr("secret ") .. entry.secret_name
                else entry.value or "",
        })
    end
    form.preview_rows = json.encode(rows)
    form.warnings = table.concat(shown.warnings or {}, "\n")
    form.local_secret_exists = shown.local_secret_exists
    form.plan_ready = true
end

--- Pede ao daemon a prévia (Command::RemoteLinkPlan): ele lê o serviço
--- remoto, sugere o endereço e diz o nome de cada variável.
function M.preview(form: Form): ()
    if form.remote_service_id == "" then
        return
    end
    local prefix = string.upper(Helpers.trim(form.env_prefix))
    local secret = Helpers.trim(form.secret_name)
    local response, problem = RemoteNetwork.call {
        RemoteLinkPlan = {
            service_id = this_service(),
            remote_server_id = form.server_id,
            remote_project_id = form.project_id,
            remote_service_id = form.remote_service_id,
            endpoint = chosen_endpoint(form),
            env_prefix = if prefix ~= "" then prefix else nil,
            secret_name = if secret ~= "" then secret else nil,
        },
    }
    local shown = response and response.RemoteLinkPlan
    if not shown then
        toast {
            message = problem or i18n.tr("resposta inválida do daemon"),
            kind = "error",
        }
        return
    end
    show_plan(form, shown)
end

local function project_of(service_id: string): string
    local State = require("../../infra/state")
    local snap = State.snap
    for _, entry in ipairs(if snap then snap.services else {}) do
        if entry.service.id == service_id then
            return entry.service.spec.project_id
        end
    end
    return ""
end

--- Copia a chave entre os servidores e grava o remote link. Ele vale a
--- partir do próximo deploy deste serviço.
function M.save(form: Form): boolean
    if not plan then
        M.preview(form)
    end
    local shown: Protocol.RemoteLinkPlan? = plan
    if not shown then
        return false
    end
    local service_id = this_service()
    -- Montado campo a campo: `table.clone` recusa o que vem do json.decode.
    local planned = shown.link
    local link: Protocol.RemoteLink = {
        remote_server_id = planned.remote_server_id,
        remote_project_id = planned.remote_project_id,
        remote_service_id = planned.remote_service_id,
        remote_service_name = planned.remote_service_name,
        endpoint = planned.endpoint,
        env_prefix = planned.env_prefix,
        env_names = planned.env_names,
        secret_name = planned.secret_name,
        last_fingerprint = planned.last_fingerprint,
    }
    link.endpoint = chosen_endpoint(form) or link.endpoint
    if (link.secret_name or "") ~= "" then
        local response, problem = RemoteNetwork.call {
            RemoteSecretCopy = {
                source = {
                    remote_server_id = form.server_id,
                    project_id = form.project_id,
                    service_id = form.remote_service_id,
                },
                destination = {
                    project_id = project_of(service_id),
                    service_id = service_id,
                },
                name = link.secret_name or "",
                generate_if_missing = form.generate,
                kind = "Hex",
                on_exists = if form.replace then "Replace" else "Keep",
            },
        }
        local copied = response and response.RemoteSecretCopied
        if not copied then
            toast {
                message = problem or i18n.tr("resposta inválida do daemon"),
                kind = "error",
            }
            return false
        end
        form.steps = i18n.tr("passos concluídos: ")
            .. table.concat(copied.steps, " → ")
            .. " · "
            .. copied.fingerprint
        link.last_fingerprint = copied.fingerprint
    end
    local response, problem = RemoteNetwork.call {
        RemoteLinkSet = {
            service_id = service_id,
            link = link,
            allow_plain = form.allow_plain,
        },
    }
    if not response then
        toast { message = problem or "", kind = "error" }
        return false
    end
    toast {
        message = i18n.tr(
            "Remote link gravado. Ele vale a partir do próximo deploy "
                .. "deste serviço: deploye o remoto primeiro, depois este."
        ),
        kind = "success",
    }
    services().fetch_service_detail(service_id)
    return true
end

function M.delete(server_id: string, remote_service_id: string): ()
    if
        not confirm {
            title = i18n.tr("Tirar o remote link?"),
            message = i18n.tr(
                "O serviço deixa de receber as variáveis no próximo deploy; "
                    .. "o secret local fica."
            ),
            confirm_label = i18n.tr("Tirar"),
            destructive = true,
        }
    then
        return
    end
    local service_id = this_service()
    local response, problem = RemoteNetwork.call {
        RemoteLinkDelete = {
            service_id = service_id,
            remote_server_id = server_id,
            remote_service_id = remote_service_id,
        },
    }
    if not response then
        toast { message = problem or "", kind = "error" }
        return
    end
    toast { message = i18n.tr("remote link removido"), kind = "success" }
    services().fetch_service_detail(service_id)
end

return M
