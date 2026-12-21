--!strict
-- handlers/shell/explorer_edit.luau — o menu Editar do Explorador: renomear
-- no lugar, copiar/recortar/colar serviços e jobs entre projetos, e
-- desfazer/refazer (renomeações e reposições).

local Protocol = require("../../types/protocol")
local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local Helpers = require("../../support/helpers")
local ProjectName = require("../../domain/project_name")
local Tree = require("../../presentation/explorer_tree")
local Selection = require("../../presentation/explorer_selection")
local ExplorerApi = require("explorer_api")
local ServiceSpec = require("../../domain/service_spec")
local Stream = require("stream")

local M = {}

type Change = { undo: () -> boolean, redo: () -> boolean }
type Copied = { kind: Tree.Kind, ref: string, name: string }

local undo_stack: { Change } = {}
local redo_stack: { Change } = {}
local clipboard: { Copied } = {}
local clipboard_is_cut = false

local explorer = ExplorerApi.get

local function warn(message: string): ()
    toast { message = message, kind = "warning" }
end

-- Depois de mudar algo no servidor: esta janela já, as outras pelo aviso.
local function changed(): ()
    Stream.refresh_now()
    explorer().publish()
    broadcast("server_changed")
end

local function can_rename(node: Tree.Node?): boolean
    if not node then
        return false
    end
    local kind = node.kind
    -- Sem ambiente: o daemon não renomeia um (só o projeto-cópia, que a árvore
    -- não mostra).
    return kind == "project"
        or kind == "service"
        or kind == "infra_item"
        or kind == "job"
end

local function can_copy(node: Tree.Node): boolean
    return node.kind == "service" or node.kind == "job"
end

-- A pasta onde colar: o projeto escolhido, senão o projeto aberto.
local function paste_folder(): Tree.Node?
    for _, node: Tree.Node? in { explorer().target(), explorer().current() } do
        if node and (node.kind == "project" or node.kind == "environment") then
            return node
        end
    end
    return nil
end

local function chosen_or_target(): { Tree.Node }
    local chosen = explorer().chosen()
    if #chosen > 0 then
        return chosen
    end
    local node = explorer().target()
    return if node then { node } else {}
end

--- O que os menus habilitam para o item escolhido.
function M.publish(chosen: Tree.Node?): ()
    local items: { Selection.Item } = {}
    for _, node in ipairs(chosen_or_target()) do
        table.insert(items, { kind = node.kind :: string, enabled = true })
    end
    local is_group = #items > 1
    local kind = if chosen and not is_group then chosen.kind else ""
    Stores.explorer.set {
        explorer_can_rename = not is_group and can_rename(chosen),
        explorer_can_copy = Selection.blocked_reason("copy", items) == nil,
        explorer_can_paste = #clipboard > 0 and paste_folder() ~= nil,
        explorer_can_properties = kind == "project"
            or kind == "environment"
            or kind == "service"
            or kind == "infra_item"
            or kind == "infra_link"
            or kind == "remote_project"
            or kind == "remote_service"
            or kind == "job",
        explorer_can_undo = #undo_stack > 0,
        explorer_can_redo = #redo_stack > 0,
    }
end

-- ── Renomear ─────────────────────────────────────────────────────────────

local function rename_project(id: string, name: string): (boolean, string)
    local reserved = ProjectName.problem(name)
    if reserved then
        return false, reserved
    end
    local api = State.api
    for _, project in ipairs(State.snap and State.snap.projects or {}) do
        if project.id == id and api then
            local ok, response = api:rpc_checked {
                ProjectUpdate = {
                    id = id,
                    name = name,
                    description = project.description,
                },
            }
            return ok, tostring(response)
        end
    end
    return false, i18n.tr("Este item não existe mais neste servidor.")
end

local function rename_service(id: string, name: string): (boolean, string)
    local api = State.api
    if not api then
        return false, ""
    end
    local ok, message = ServiceSpec.update(
        api,
        id,
        function(spec: Protocol.ServiceSpec): ()
            spec.name = name
        end
    )
    return ok, message or i18n.tr("erro ao carregar o serviço")
end

local function rename_job(id: string, name: string): (boolean, string)
    local api = State.api
    if not api then
        return false, ""
    end
    local ok, response =
        api:rpc_checked { JobRename = { job_id = id, name = name } }
    return ok, tostring(response)
end

local function rename(kind: string, ref: string, name: string): boolean
    local ok, message
    if kind == "job" then
        ok, message = rename_job(ref, name)
    elseif kind == "service" or kind == "infra_item" then
        ok, message = rename_service(ref, name)
    else
        ok, message = rename_project(ref, name)
    end
    if not ok then
        toast { message = message, kind = "error" }
        return false
    end
    if kind == "infra_item" then
        require("../../presentation/infra_view").load()
    end
    changed()
    return true
end

--- Troca o nome do item por um campo, já com o nome atual.
function M.start_rename(path: string): ()
    local node = explorer().node(path)
    if not node or not can_rename(node) then
        return
    end
    Stores.explorer.set {
        explorer_renaming = path,
        explorer_rename_text = node.name,
    }
end

function M.type_name(text: string): ()
    Stores.explorer.set { explorer_rename_text = text }
end

function M.cancel_rename(): ()
    Stores.explorer.set { explorer_renaming = "" }
end

--- Grava o nome digitado (Enter, ou um clique em outro lugar). Vazio ou
--- igual ao atual só fecha o campo.
function M.commit_rename(): ()
    local path = Stores.explorer.explorer_renaming or ""
    if path == "" then
        return
    end
    local name = Helpers.trim(Stores.explorer.explorer_rename_text)
    local node = explorer().node(path)
    M.cancel_rename()
    if not node or name == "" or name == node.name then
        return
    end
    local kind, ref, previous = node.kind, node.ref, node.name
    if not rename(kind, ref, name) then
        return
    end
    redo_stack = {}
    table.insert(undo_stack, {
        undo = function(): boolean
            return rename(kind, ref, previous)
        end,
        redo = function(): boolean
            return rename(kind, ref, name)
        end,
    })
    explorer().publish()
end

-- ── Desfazer e refazer ───────────────────────────────────────────────────

function M.undo(): ()
    local change = table.remove(undo_stack)
    if change and change.undo() then
        table.insert(redo_stack, change)
    end
    explorer().publish()
end

function M.redo(): ()
    local change = table.remove(redo_stack)
    if change and change.redo() then
        table.insert(undo_stack, change)
    end
    explorer().publish()
end

-- ── Copiar, recortar e colar ─────────────────────────────────────────────

local function take(nodes: { Tree.Node }, is_cut: boolean): ()
    local items: { Copied } = {}
    local skipped_service = false
    for _, node in ipairs(nodes) do
        if is_cut and node.kind == "service" then
            skipped_service = true
        elseif can_copy(node) then
            table.insert(
                items,
                { kind = node.kind, ref = node.ref, name = node.name }
            )
        end
    end
    if skipped_service then
        warn(
            i18n.tr(
                "Um serviço não muda de projeto: os volumes e o endereço "
                    .. "são dele. Use Copiar."
            )
        )
    end
    if #items == 0 then
        return
    end
    clipboard = items
    clipboard_is_cut = is_cut
    explorer().publish()
    toast {
        message = string.format(
            if is_cut
                then i18n.tr("%d item(ns) recortado(s)")
                else i18n.tr("%d item(ns) copiado(s)"),
            #items
        ),
        kind = "info",
    }
end

function M.copy(path: string?): ()
    local node = explorer().node(path or "")
    take(if node then { node } else chosen_or_target(), false)
end

function M.cut(path: string?): ()
    local node = explorer().node(path or "")
    take(if node then { node } else chosen_or_target(), true)
end

-- Um nome livre na pasta: `api`, `api-copia`, `api-copia-2`…
local function free_name(folder: Tree.Node, kind: string, name: string): string
    local taken: { [string]: boolean } = {}
    for _, child in ipairs(folder.children) do
        if child.kind == kind then
            taken[string.lower(child.name)] = true
        end
    end
    if not taken[string.lower(name)] then
        return name
    end
    local base = name .. i18n.tr("-copia")
    local candidate = base
    local number = 2
    while taken[string.lower(candidate)] do
        candidate = base .. "-" .. tostring(number)
        number += 1
    end
    return candidate
end

-- Copia um serviço pelo mesmo pacote do "Exportar…", sem deploy e sem os
-- domínios (que continuam no original). Devolve o erro.
local function paste_service(item: Copied, folder: Tree.Node): string?
    local api = State.api
    if not api then
        return ""
    end
    local export_ok, export_response = api:rpc_checked {
        ServiceExport = {
            service_id = item.ref,
            include_values = true,
            project_env_keys = json.array({}),
        },
    }
    if not export_ok or not export_response.ServiceBundleYaml then
        return tostring(export_response)
    end
    local import_ok, import_response = api:rpc_checked {
        ServiceImport = {
            yaml = export_response.ServiceBundleYaml.yaml,
            project_id = folder.ref,
            name = free_name(folder, "service", item.name),
            drop_domains = true,
            deploy = false,
            dry_run = false,
        },
    }
    if not import_ok then
        return tostring(import_response)
    end
    local report = import_response.ServiceImportReport
    if report and #(report.missing_secrets or {}) > 0 then
        warn(
            i18n.tr("Secrets a preencher na cópia: ")
                .. table.concat(report.missing_secrets, ", ")
        )
    end
    return nil
end

local function paste_job(item: Copied, folder: Tree.Node): string?
    local api = State.api
    local job = State.jobs_by_id[item.ref]
    if not api or not job then
        return i18n.tr("Este item não existe mais neste servidor.")
    end
    local same_project = job.project_id == folder.ref
    local ok, response = api:rpc_checked {
        JobCreate = {
            project_id = folder.ref,
            name = free_name(folder, "job", item.name),
            description = job.description,
            compose = job.compose,
            main_service = job.main_service,
            git_source = job.git_source,
            recurrence = job.recurrence,
            env_vars = job.env_vars,
            env_comments = job.env_comments,
            -- O serviço que dispara o job é do projeto de origem.
            trigger_service_id = if same_project
                then job.trigger_service_id
                else nil,
        },
    }
    if not ok then
        return tostring(response)
    end
    if clipboard_is_cut then
        local delete_ok, delete_response =
            api:rpc_checked { JobDelete = { id = item.ref } }
        if not delete_ok then
            return tostring(delete_response)
        end
    end
    return nil
end

--- Cola na pasta de projeto `path`, ou na escolhida/aberta.
function M.paste(path: string?): ()
    local folder = explorer().node(path or "") or paste_folder()
    if #clipboard == 0 or not folder then
        return
    end
    local items = clipboard
    if clipboard_is_cut then
        for _, item in ipairs(items) do
            local job = State.jobs_by_id[item.ref]
            if job and job.project_id == folder.ref then
                warn(i18n.tr("O job já está neste projeto."))
                return
            end
        end
        local confirmed = confirm {
            title = i18n.tr("Mover para este projeto?"),
            message = i18n.tr(
                "O job é recriado no projeto de destino e apagado do atual, "
                    .. "com o histórico de execuções."
            ),
            confirm_label = i18n.tr("Mover"),
            destructive = true,
        }
        if not confirmed then
            return
        end
    end
    local pasted = 0
    for _, item in ipairs(items) do
        local problem = if item.kind == "service"
            then paste_service(item, folder)
            else paste_job(item, folder)
        if problem then
            toast { message = item.name .. ": " .. problem, kind = "error" }
        else
            pasted += 1
        end
    end
    if clipboard_is_cut then
        clipboard = {}
    end
    if pasted > 0 then
        toast {
            message = string.format(i18n.tr("%d item(ns) colado(s)"), pasted),
            kind = "success",
        }
        changed()
    end
end

return M
