--!strict
--!nolint FunctionUnused
-- handlers/projects/projects.luau — grade de projetos: criar/editar/remover
-- projeto, variáveis de ambiente de projeto, ações de serviço a partir do card
-- do grid (parar/remover), e o "Stop All" de todo o cluster (topbar).

local Protocol = require("../../types/protocol")
local Stores = require("../../infra/screen_stores")
local Revision = require("../../infra/revision")
local State = require("../../infra/state")
local Infra = require("../../presentation/infra_view")
local Helpers = require("../../support/helpers")
local format = require("../../presentation/format")
local Stream = require("../shell/stream")
local EnvRows = require("env_rows")
local History = require("../shell/history")
local ProjectDatabases = require("project_databases")
local JobScreen = require("../jobs/job_screen")

local M = {}

-- Abrir a lista de serviços de um projeto (grade read-only via snapshot).
function M.open_project(project_id: string, tab_name: string?): ()
    History.push()
    State.revealed_secrets = {}
    Stores.selection_project.set("selected_project_id", project_id)
    Stores.navigation.set { view = "project_services" }
    Stores.project_services.set { project_tab = tab_name or "services" }
    State.session.project_edit_pending = false
    Stores.project_services.set { project_action_message = "" }
    Stores.project_env.set { project_env_text_open = false }
    Stores.project_services.set { project_loading = true }
    Stream.update_open_project()
    ProjectDatabases.load()
end

-- Voltar (history.luau) reabre o projeto pelo mesmo caminho do clique e
-- devolve a aba.
History.register("project_services", function(snap)
    M.open_project(snap.selected_project_id or "", snap.project_tab)
end)

-- ── Criar projeto (agora em uma JANELA à parte) ──────────────────────────

-- Recebe mensagens de OUTRAS janelas (glacier broadcast). Em ambos os casos
-- força um refresh imediato do snapshot (o card novo aparece na hora, sem
-- esperar o próximo tick do SSE) e confirma num toast:
--   "project_created" — a janela de cadastro de projeto concluiu.
--   "service_created" — a janela do wizard de serviço concluiu (a grade
--                       do projeto aberto é reconstruída pelo
--                       update_open_project).
function on_broadcast(event: string, payload: any): ()
    require("../../infra/pin_trace").log("projects on_broadcast " .. event)
    local name = (type(payload) == "table" and payload.name) or ""
    if event == "project_created" then
        toast {
            message = tostring(
                i18n.tr('Projeto "')
                    .. (name ~= "" and name or "projeto")
                    .. i18n.tr('" criado')
            ),
            kind = "success",
        }
        Stream.refresh_now()
    elseif event == "services_reordered" then
        toast {
            message = tostring(i18n.tr("Serviços reordenados")),
            kind = "success",
        }
        Stream.refresh_now()
    elseif event == "service_created" then
        toast {
            message = tostring(
                i18n.tr('Serviço "')
                    .. (name ~= "" and name or i18n.tr("serviço"))
                    .. i18n.tr('" criado')
            ),
            kind = "success",
        }
        -- Item criado pela tela Infra: a lista dela vem de `InfraList`.
        if Stores.navigation.view == "infra" then
            Infra.load()
        end
        Stream.refresh_now()
    elseif event == "job_created" then
        toast {
            message = tostring(
                i18n.tr('Job "')
                    .. (name ~= "" and name or "job")
                    .. i18n.tr('" criado')
            ),
            kind = "success",
        }
        Stream.refresh_now()
        local job_id = type(payload) == "table" and payload.id or nil
        if job_id then
            JobScreen.open(job_id)
        end
    elseif event == "registry_token_created" then
        toast {
            message = tostring(
                i18n.tr('Token "')
                    .. (name ~= "" and name or "token")
                    .. i18n.tr('" criado')
            ),
            kind = "success",
        }
        require("../../presentation/registry_view").refresh_tokens()
    elseif event == "desktop_layout_changed" then
        require("../../domain/desktop_layout").receive(payload)
    elseif event == "explorer_layout_changed" then
        require("../shell/explorer").publish()
    end
end

-- ── Criar / remover projeto ──────────────────────────────────────────────

-- NOTA: create_project (formulário inline, removido da UI em favor da janela
-- acima) é mantido por ser reutilizável — um fluxo de criação embutido poderia
-- voltar a chamá-lo. Hoje não há call-site na UI. Devolve se criou, para quem
-- chama limpar o próprio formulário.
function M.create_project(raw_name: string, raw_description: string): boolean
    local api = State.api
    if not api then
        return false
    end
    local name = Helpers.trim(raw_name)
    if name == "" then
        return false
    end
    local description = Helpers.trim(raw_description)
    local create_command = {
        ProjectCreate = {
            name = name,
            description = (description ~= "" and description or nil),
        },
    }
    local rpc_ok, rpc_response = api:rpc_checked(create_command)
    if rpc_ok then
        toast {
            message = tostring(
                i18n.tr('Projeto "') .. name .. i18n.tr('" criado')
            ),
            kind = "success",
        }
        Stream.refresh_now()
    else
        toast {
            message = tostring(rpc_response),
            kind = "error",
        }
    end
    return rpc_ok
end

function M.delete_project(project_id: string): ()
    if project_id == "" then
        return
    end
    local confirmed = confirm {
        title = i18n.tr("Remover projeto?"),
        message = i18n.tr(
            "O projeto será removido. Só é possível remover projetos sem "
                .. "serviços."
        ),
        confirm_label = i18n.tr("Remover projeto"),
        destructive = true,
    }

    if not confirmed then
        return
    end

    local api = State.api
    if not api or project_id == "" then
        return
    end
    Stores.project_services.set {
        project_action_message = i18n.tr("removendo…"),
    }
    local project_delete_ok, project_delete_response =
        api:rpc_checked { ProjectDelete = { id = project_id } }
    if project_delete_ok then
        History.drop("selected_project_id", project_id)
        Stores.selection_project.set { selected_project_id = "" }
        Stores.navigation.set { view = "projects" }
        toast {
            message = tostring(i18n.tr("Projeto removido")),
            kind = "success",
        }
        Stream.refresh_now()
    else
        Stores.project_services.set {
            project_action_message = i18n.tr("erro: ")
                .. project_delete_response,
        }
        toast { message = tostring(project_delete_response), kind = "error" }
    end
end

-- ── Renomear/descrever projeto (cabeçalho de project_services) ─────────
--
-- Igual ao título do serviço (services.luau → service_title_change): nome e
-- descrição são inputs disfarçados de texto, sem botão "Editar". Cada tecla
-- reinicia `project_save_timer` (grava 0,5 s depois da última) e
-- `project_toast_timer` (o aviso "Projeto salvo" só sai depois de 2 s sem nova
-- gravação). Enquanto há texto digitado ainda não gravado
-- (`State.session.project_edit_pending`), o refresh do stream (stream.luau)
-- não pode sobrescrever os campos com o valor antigo do servidor.
local PROJECT_SAVE_DELAY_MS = 500
local PROJECT_TOAST_IDLE_MS = 2000
local project_save_timer: any = nil
local project_toast_timer: any = nil

local typed_name: string? = nil
local typed_description: string? = nil
local function project_edit_save(): ()
    project_save_timer = nil
    local project_id = Stores.selection_project.selected_project_id or ""
    local api = State.api
    local name =
        Helpers.trim(typed_name or Stores.project_services.edit_project_name)
    local description = Helpers.trim(
        typed_description or Stores.project_services.edit_project_description
    )
    -- Saiu do projeto no meio do debounce, nome vazio (nunca é gravado; o
    -- campo volta ao nome real no próximo refresh) ou nada mudou: nada a
    -- gravar.
    if
        project_id == ""
        or not api
        or name == ""
        or (
            name == State.session.project_name
            and description == (State.session.project_description or "")
        )
    then
        State.session.project_edit_pending = false
        typed_name, typed_description = nil, nil
        if name == "" then
            Revision.bump()
        end
        return
    end
    local project_update_ok, project_update_response = api:rpc_checked {
        ProjectUpdate = {
            id = project_id,
            name = name,
            description = (description ~= "" and description or nil),
        },
    }
    State.session.project_edit_pending = false
    typed_name, typed_description = nil, nil
    if project_update_ok then
        Stores.project_services.set("edit_project_name", name)
        Stores.project_services.set("edit_project_description", description)
        Stores.project_services.set { project_action_message = "" }
        State.session.project_name = name
        State.session.project_description = description
        if project_toast_timer then
            project_toast_timer:cancel()
        end
        project_toast_timer = after(PROJECT_TOAST_IDLE_MS, function(): ()
            project_toast_timer = nil
            toast { message = i18n.tr("Projeto salvo"), kind = "success" }
        end)
    else
        Stores.project_services.set {
            project_action_message = i18n.tr("erro: ")
                .. project_update_response,
        }
        toast {
            message = tostring(project_update_response),
            kind = "error",
        }
    end
end

local function project_edit_schedule(): ()
    State.session.project_edit_pending = true
    if project_save_timer then
        project_save_timer:cancel()
    end
    project_save_timer = after(PROJECT_SAVE_DELAY_MS, project_edit_save)
end

-- on_change do nome (título do cabeçalho).
local function project_title_change(value: string): ()
    typed_name = value
    project_edit_schedule()
end

-- on_change da descrição (subtítulo do cabeçalho).
function M.project_description_change(value: string): ()
    typed_description = value
    project_edit_schedule()
end

-- ── Variáveis de ambiente do projeto (aba "Variáveis") ──────────────────
-- Fluxo idêntico ao do serviço: env_vars + env_comments (`# ...` ancorados por
-- key). O `mutate` recebe uma tabela `pe = { env_vars, env_comments }` e a
-- altera in place; enviamos as duas listas no ProjectEnvSet.

-- O env de um projeto, como o `ProjectEnvSet` grava.
export type ProjectEnvRecord = {
    env_vars: { Protocol.EnvVar },
    env_comments: { Protocol.EnvComment },
}

function M.with_project_env(
    mutate: (project_env_record: ProjectEnvRecord) -> ()
): ()
    local project_id = Stores.selection_project.selected_project_id or ""
    local api = State.api
    if project_id == "" or not api then
        return
    end
    local project_list_response = api:fetch("ProjectList")
    local projects = project_list_response and project_list_response.Projects
    if not projects then
        return
    end
    local found_project: Protocol.Project? = nil
    for _, project in ipairs(projects) do
        if project.id == project_id then
            found_project = project
            break
        end
    end
    if found_project == nil then
        return
    end
    local project_env_record: ProjectEnvRecord = {
        env_vars = found_project.env_vars or json.array {},
        env_comments = found_project.env_comments or json.array {},
    }
    mutate(project_env_record)
    local project_env_set_ok, project_env_set_response = api:rpc_checked {
        ProjectEnvSet = {
            project_id = project_id,
            env_vars = project_env_record.env_vars,
            env_comments = project_env_record.env_comments,
        },
    }
    if project_env_set_ok then
        EnvRows.publish(
            "project",
            format.env_json_with_comments(
                project_env_record.env_vars,
                project_env_record.env_comments
            )
        )
        Stores.project_services.set {
            project_env_count = #project_env_record.env_vars,
        }
        -- Não sobrescrever o textarea enquanto o usuário edita (ver
        -- stream.luau).
        if not Helpers.is_true(Stores.project_env.project_env_text_open) then
            local dotenv = format.env_dotenv_with_comments(
                project_env_record.env_vars,
                project_env_record.env_comments
            )
            Stores.project_env.set("project_env_text", dotenv)
        end
        toast { message = tostring("Salvo"), kind = "success" }
    else
        toast { message = tostring(project_env_set_response), kind = "error" }
    end
end

local function add_env(
    key: string,
    raw_value: string,
    from_secret: boolean
): boolean
    -- Duas formas de virar referência de secret (a que o daemon decifra no
    -- deploy, deploy/env_resolve.rs):
    --   • "usar secret" marcado (components/add_env_form) — o campo
    --     valor carrega o NOME puro do secret, não o conteúdo;
    --   • `<secret:NOME>`/`secret:NOME` digitado no valor, como no editor
    --     .env.
    if not Helpers.confirm_env_key(key, Stores.project_env.project_env) then
        return false
    end
    local secret_name: string? = Helpers.parse_secret_ref(raw_value)
    if from_secret and secret_name == nil then
        -- Modo secret: o valor JÁ é o nome (o chip preenche assim).
        local name = Helpers.trim(raw_value)
        if name == "" then
            toast { message = i18n.tr("escolha um secret"), kind = "warning" }
            return false
        end
        secret_name = name
    end
    M.with_project_env(function(project_env_record: any): ()
        local kept = json.array {}
        for _, env_var in ipairs(project_env_record.env_vars) do
            if env_var.key ~= key then
                table.insert(kept, env_var)
            end
        end
        local value = secret_name and { Secret = secret_name }
            or { Plain = raw_value }
        table.insert(kept, { key = key, value = value })
        project_env_record.env_vars = kept
    end)
    return true
end

-- ── Editor .env do projeto (mesmo fluxo do serviço) ─────────────────────

local function cancel_env_text(): ()
    Stores.project_env.set { project_env_text_open = false }
end

local function import_env_text(text: string): ()
    local vars, comments, errors = Helpers.parse_dotenv(text)
    if #errors > 0 then
        toast {
            message = Helpers.dotenv_errors_message(errors),
            kind = "error",
        }
        return
    end
    local confirmed = confirm {
        title = i18n.tr("Substituir as variáveis?"),
        message = i18n.tr(
            "Todas as variáveis do projeto serão substituídas pelo texto do "
                .. "editor."
        ),
        confirm_label = i18n.tr("Substituir"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    M.with_project_env(function(project_env_record: any): ()
        project_env_record.env_vars = vars
        project_env_record.env_comments = comments
    end)
    Stores.project_env.set { project_env_text_open = false }
end

-- ── Ações de serviço a partir de um card do grid do projeto ─────────────
-- O grid se atualiza no próximo snapshot; refresh_now traz isso pra hora.

function M.service_stop_id(service_id: string): ()
    local confirmed = confirm {
        title = i18n.tr("Parar serviço?"),
        message = i18n.tr(
            "O tráfego para este serviço será interrompido até um novo deploy."
        ),
        confirm_label = i18n.tr("Parar"),
        destructive = true,
    }

    if not confirmed then
        return
    end

    local api = State.api
    if not api then
        return
    end
    Stores.project_services.set {
        project_action_message = i18n.tr("enviando…"),
    }
    local service_stop_ok, service_stop_response =
        api:rpc_checked { ServiceStop = { service_id = service_id } }
    Stores.project_services.set(
        "project_action_message",
        service_stop_ok and i18n.tr("serviço parado")
            or ("erro: " .. service_stop_response)
    )
    if not service_stop_ok then
        toast { message = tostring(service_stop_response), kind = "error" }
    end
    Stream.refresh_now()
end

-- "Parar e remover" do cartão do serviço e do menu do Explorador: confirma
-- (avisando os jobs que caem junto), para, pergunta pelos volumes e remove.
function M.stop_delete_service(service_id: string): ()
    -- Jobs gatilhados por este serviço são removidos em cascata
    -- pelo daemon — avisa quais no confirm (jobs_by_id vem do snapshot).
    local deployment_names = {}
    for _, job in State.jobs_by_id do
        if job.trigger_service_id == service_id then
            table.insert(deployment_names, tostring(job.name))
        end
    end
    local message = i18n.tr("O serviço será parado e removido.")
    if #deployment_names > 0 then
        table.sort(deployment_names)
        message = message
            .. i18n.tr(
                "Os jobs que dependem dele também serão "
                    .. "removidos, com histórico: "
            )
            .. table.concat(deployment_names, ", ")
            .. "."
    end
    message = message .. i18n.tr(" Essa ação não pode ser desfeita.")
    local confirmed = confirm {
        title = i18n.tr("Parar e remover serviço?"),
        message = message,
        confirm_label = i18n.tr("Remover"),
        destructive = true,
    }

    if not confirmed then
        return
    end

    local api = State.api
    if not api then
        return
    end
    Stores.project_services.set {
        project_action_message = i18n.tr("removendo…"),
    }
    local service_stop_ok, service_stop_response =
        api:rpc_checked { ServiceStop = { service_id = service_id } }
    if not service_stop_ok then
        Stores.project_services.set {
            project_action_message = i18n.tr("erro ao parar: ")
                .. service_stop_response,
        }
        toast { message = tostring(service_stop_response), kind = "error" }
        return
    end
    -- Segunda pergunta: os volumes (os dados) vão junto? Não = ficam no
    -- servidor e aparecem como órfãos em Runtime → Volumes.
    local delete_volumes = confirm {
        title = i18n.tr(
            "Apagar também os volumes deste serviço (os dados)?"
        ),
        message = i18n.tr(
            "Apagar = os dados são apagados, sem volta. Manter = os volumes "
                .. "ficam no servidor e aparecem como órfãos na tela Runtime "
                .. "→ "
                .. "Volumes."
        ),
        confirm_label = i18n.tr("Apagar os dados"),
        cancel_label = i18n.tr("Manter os volumes"),
        destructive = true,
    }
    -- Terceira pergunta, só se a stack usa volumes emprestados (externos):
    -- eles já existiam antes dela e nunca saem sem uma escolha própria.
    local delete_external = false
    local borrowed = require("../services/volumes").borrowed_by(service_id)
    if #borrowed > 0 then
        delete_external = confirm {
            title = i18n.tr("Apagar também os volumes emprestados?"),
            message = string.format(
                i18n.tr(
                    "Este serviço usa volumes que já existiam antes dele "
                        .. "(external): %s. "
                        .. "Apagar = esses dados somem também. Manter = eles "
                        .. "ficam no servidor."
                ),
                table.concat(borrowed, ", ")
            ),
            confirm_label = i18n.tr("Apagar os emprestados"),
            cancel_label = i18n.tr("Manter os emprestados"),
            destructive = true,
        }
    end
    local service_delete_ok, service_delete_response = api:rpc_checked {
        ServiceDelete = {
            id = service_id,
            delete_volumes = delete_volumes == true,
            delete_external_volumes = delete_external == true,
        },
    }
    Stores.project_services.set(
        "project_action_message",
        service_delete_ok and i18n.tr("serviço parado e removido")
            or (i18n.tr("erro ao remover: ") .. service_delete_response)
    )
    if service_delete_ok then
        History.drop("selected_service", service_id)
        toast {
            message = tostring(i18n.tr("Serviço removido")),
            kind = "success",
        }
    else
        toast { message = tostring(service_delete_response), kind = "error" }
    end
    Stream.refresh_now()
end

-- "Deploy" do projeto (cabeçalho do projeto e menu do Explorador): mostra a
-- ordem de tudo e pede aceitar/rejeitar.
function M.deploy_all(project_id: string): ()
    local api = State.api
    if not api or project_id == "" then
        return
    end
    local plan_ok, plan_response = api:rpc_checked {
        ProjectDeployPlan = {
            project_id = project_id,
            skip_running = false,
        },
    }
    if not plan_ok or not plan_response.DeployBatch then
        toast {
            message = tostring(
                plan_ok and i18n.tr("resposta inesperada do daemon")
                    or plan_response
            ),
            kind = "error",
        }
        return
    end
    if #plan_response.DeployBatch == 0 then
        toast {
            message = tostring(i18n.tr("Nada para deployar")),
            kind = "info",
        }
        return
    end
    local accepted = confirm {
        title = i18n.tr("Deploy do projeto"),
        message = i18n.tr("Ordem em que entram na fila:") .. "\n" .. require(
            "../services/services"
        ).plan_order_text(plan_response.DeployBatch),
        confirm_label = i18n.tr("Aceitar"),
        cancel_label = i18n.tr("Rejeitar"),
    }
    if accepted then
        require("../services/services").run_batch {
            ProjectDeploy = {
                project_id = project_id,
                skip_running = false,
            },
        }
    end
end

-- ── Stop All (topbar) ────────────────────────────────────────────────────

-- Para os outros handlers abrirem um projeto pelo mesmo caminho do clique
-- (handlers/projects/environments.luau).
M.add_env = add_env
M.title_change = project_title_change
M.description_change = M.project_description_change
M.import_text = import_env_text
M.cancel_text = cancel_env_text

return M
