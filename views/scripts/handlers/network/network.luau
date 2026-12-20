--!strict
--!nolint FunctionUnused
-- handlers/network/network.luau — a rede entre servidores
-- (docs/plano-rede-entre-servidores.md) nas telas: a aba Settings →
-- Servidores (cadastrar, testar, renomear, remover) e o serviço remoto
-- aberto na pasta Rede do Explorador, que só mostra; "Deployar lá",
-- "Exportar para cá" e "Conectar a serviço local" são ações explícitas.

local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local Helpers = require("../../support/helpers")
local RemoteNetwork = require("../../domain/remote_network")
local Presentation = require("../../presentation/remote_network")

local M = {}

local function explorer()
    return require("../shell/explorer")
end

-- ── Settings → Servidores ───────────────────────────────────────────────

local function publish_servers(): ()
    local rows = json.array({})
    for _, server in ipairs(RemoteNetwork.servers()) do
        table.insert(rows, Presentation.server_row(server))
    end
    Stores.remote_servers.set {
        remote_servers_rows = rows,
        remote_servers_count = tostring(#rows),
    }
end

-- A árvore do Explorador mostra os servidores: cada mudança a refaz.
local function changed(): ()
    publish_servers()
    explorer().publish()
end

function M.settings_refresh(): ()
    local problem = RemoteNetwork.refresh_servers()
    Stores.remote_servers.set { remote_servers_message = problem or "" }
    changed()
end

--- Cadastra um servidor pelo token de conexão dele (`rustployd access-key`
--- no outro servidor). O daemon testa antes de gravar; devolve se gravou.
function M.settings_save(access_key: string, name: string): boolean
    local key = Helpers.trim(access_key)
    if key == "" then
        toast {
            message = i18n.tr("Cole o token de conexão do outro servidor."),
            kind = "warning",
        }
        return false
    end
    Stores.remote_servers.set {
        remote_servers_message = i18n.tr("testando a conexão…"),
    }
    local typed_name = Helpers.trim(name)
    local server, problem = RemoteNetwork.save(
        nil,
        if typed_name ~= "" then typed_name else nil,
        key
    )
    if not server then
        Stores.remote_servers.set { remote_servers_message = problem or "" }
        toast { message = problem or "", kind = "error" }
        return false
    end
    Stores.remote_servers.set { remote_servers_message = "" }
    changed()
    toast {
        message = i18n.tr("Servidor cadastrado: ") .. server.name,
        kind = "success",
    }
    return true
end

function M.settings_test(id: string): ()
    local server, problem = RemoteNetwork.test(id)
    changed()
    if not server then
        toast { message = problem or "", kind = "error" }
        return
    end
    local row = Presentation.server_row(server)
    toast {
        message = server.name .. ": " .. row.status,
        kind = if row.tone == "ok" then "success" else "warning",
    }
end

function M.settings_rename(id: string, name: string): boolean
    local typed = Helpers.trim(name)
    if typed == "" then
        return false
    end
    local server, problem = RemoteNetwork.save(id, typed, nil)
    if not server then
        toast { message = problem or "", kind = "error" }
        return false
    end
    changed()
    toast { message = i18n.tr("Servidor renomeado"), kind = "success" }
    return true
end

function M.settings_delete(id: string): ()
    local server = RemoteNetwork.server(id)
    local name = if server then server.name else id
    if
        not confirm {
            title = i18n.tr("Remover o servidor?"),
            message = i18n.tr("Remover o cadastro de ")
                .. name
                .. i18n.tr(
                    "? Nada muda no servidor remoto; os remote links que "
                        .. "apontam para ele continuam entregando o que "
                        .. "gravaram."
                ),
            confirm_label = i18n.tr("Remover"),
            destructive = true,
        }
    then
        return
    end
    local problem = RemoteNetwork.delete(id)
    if problem then
        toast { message = problem, kind = "error" }
        return
    end
    changed()
    toast { message = i18n.tr("Servidor removido"), kind = "success" }
end

-- ── O serviço remoto no Explorador ──────────────────────────────────────

--- Deployar lá: um DeployStart no servidor remoto, depois de confirmar.
function M.deploy_there(): ()
    local store = Stores.network
    local server_id = store.network_server_id or ""
    local service_id = store.network_service_id or ""
    if server_id == "" or service_id == "" then
        return
    end
    local name = store.network_service_name or ""
    local server_name = store.network_server_name or ""
    if
        not confirm {
            title = i18n.tr("Deployar no servidor remoto?"),
            message = i18n.tr("Deployar ")
                .. name
                .. i18n.tr(" em ")
                .. server_name
                .. "?",
            confirm_label = i18n.tr("Deployar lá"),
        }
    then
        return
    end
    local response, problem = RemoteNetwork.rpc(
        server_id,
        { DeployStart = { service_id = service_id } }
    )
    if not response then
        toast { message = problem or "", kind = "error" }
        return
    end
    Stores.network.set {
        network_message = i18n.tr("deploy remoto enfileirado"),
    }
    toast {
        message = i18n.tr("Deploy enfileirado em ") .. server_name,
        kind = "success",
    }
end

--- Os secrets que o serviço remoto usa vão selados para o projeto daqui
--- (RemoteServiceSecretsCopy: o valor não passa pelo cliente). Um que já
--- exista aqui com outro valor fica como está e vira aviso; falhar não
--- impede o import.
local function copy_secrets_here(
    server_id: string,
    service_id: string,
    project_id: string
): ()
    local response, problem = RemoteNetwork.call {
        RemoteServiceSecretsCopy = {
            remote_server_id = server_id,
            remote_service_id = service_id,
            project_id = project_id,
        },
    }
    local items = response and response.RemoteServiceSecretsCopied
    if not items then
        toast {
            message = i18n.tr("Secrets não copiados: ")
                .. (problem or i18n.tr("resposta inválida do daemon")),
            kind = "warning",
        }
        return
    end
    local copied, failed = {}, {}
    for _, item in ipairs(items) do
        if item.error then
            table.insert(failed, `{item.name} ({item.error})`)
        else
            table.insert(copied, item.name)
        end
    end
    if #copied > 0 then
        toast {
            message = i18n.tr("Secrets copiados para o projeto: ")
                .. table.concat(copied, ", "),
            kind = "success",
        }
    end
    if #failed > 0 then
        toast {
            message = i18n.tr("Secrets não copiados: ")
                .. table.concat(failed, "; "),
            kind = "warning",
        }
    end
end

--- Exportar para cá: o pacote do serviço remoto, sem valores, vai para o
--- passo "Importar" do assistente de novo serviço, no projeto escolhido,
--- e os secrets que ele usa vêm selados. A pessoa revê antes de criar.
function M.export_here(): ()
    local store = Stores.network
    local server_id = store.network_server_id or ""
    local service_id = store.network_service_id or ""
    local project_id = store.network_local_project_id or ""
    if project_id == "" then
        toast {
            message = i18n.tr(
                "Escolha o projeto daqui que recebe o serviço."
            ),
            kind = "warning",
        }
        return
    end
    local response, problem = RemoteNetwork.rpc(server_id, {
        ServiceExport = { service_id = service_id, include_values = false },
    })
    local bundle = response and response.ServiceBundleYaml
    if not bundle then
        toast {
            message = problem or i18n.tr("resposta inválida do daemon"),
            kind = "error",
        }
        return
    end
    copy_secrets_here(server_id, service_id, project_id)
    local snap = State.snap
    for _, project in ipairs(if snap then snap.projects else {}) do
        if project.id == project_id then
            State.session.project_name = project.name
        end
    end
    require("../services/wizard").open_wizard(project_id, "import", false, {
        yaml = bundle.yaml,
        file = i18n.tr("pacote de ") .. (store.network_server_name or ""),
    })
end

--- Conectar a serviço local: abre a aba Avançado do serviço daqui com o
--- formulário "Conectar serviço remoto" já apontando para este remoto.
function M.connect_local(): ()
    local store = Stores.network
    local local_service = store.network_local_service_id or ""
    if local_service == "" then
        toast {
            message = i18n.tr("Escolha o serviço daqui que vai usar este."),
            kind = "warning",
        }
        return
    end
    Stores.remote_link_prefill.set {
        remote_link_prefill = (store.network_server_id or "")
            .. "|"
            .. (store.network_project_id or "")
            .. "|"
            .. (store.network_service_id or ""),
    }
    explorer().open_ref("service", local_service, "advanced")
end

return M
