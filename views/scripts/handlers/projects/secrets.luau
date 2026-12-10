--!strict
--!nolint FunctionUnused
-- handlers/projects/secrets.luau — aba "Secrets" do projeto: criar/sobrescrever e
-- apagar valores cifrados, e o atalho "usar secret" da aba Variáveis.
--
-- A UI é write-only DE PROPÓSITO: o daemon só devolve os NOMES (SecretList →
-- Response::SecretNames), nunca o blob cifrado, então não há o que exibir nem
-- como "editar" um valor — sobrescrever é salvar outro com o mesmo nome
-- (o SecretSet do daemon faz ON CONFLICT DO UPDATE). Ver docs/secrets.md.
--
-- A lista em si não é buscada aqui: vem no snapshot (`projects[].secrets`),
-- montada por handlers/shell/stream.luau em
-- ctx.project_secrets/project_secrets_count.

local Screens = require("../../infra/screen_stores")
local State = require("../../infra/state")
local Helpers = require("../../support/helpers")
local Stream = require("../shell/stream")
local MoveTarget = require("./move_target")

-- Nomes atualmente conhecidos (do snapshot já renderizado), para saber se um
-- SecretSet cria ou substitui — o daemon não distingue os dois casos.
local function known_names(): { [string]: boolean }
    local names_set = {}
    local json_decode_ok, rows = Helpers.decode_list(Screens.add_env_form_shared.project_secrets)
    if json_decode_ok and type(rows) == "table" then
        for _, row in ipairs(rows) do
            names_set[tostring(row.name)] = true
        end
    end
    return names_set
end

local M = {}

function M.add_secret(name: string, value: string): boolean
    local project_id = Screens.selection_project.selected_project_id or ""
    local api = State.api
    if project_id == "" or not api then
        return false
    end
    local replacing = known_names()[name] == true
    local secret_set_ok, secret_set_response = api:rpc_checked {
        SecretSet = { project_id = project_id, name = name, value = value },
    }
    if not secret_set_ok then
        toast { message = tostring(secret_set_response), kind = "error" }
        return false
    end
    local message = i18n.tr('Secret "') .. name .. i18n.tr('" criado')
    if replacing then
        message = i18n.tr('Secret "')
            .. name
            .. i18n.tr('" substituído — o novo valor vale no próximo deploy')
    end
    toast { message = message, kind = "success" }
    Stream.refresh_now()
    return true
end

-- ── Movimentos (SecretMove) a partir do PROJETO ─────────────────────────────
-- O destino dos "↓ para o serviço" é o serviço escolhido no <select> do topo
-- da aba (scripts/move_target.luau); os outros movimentos não precisam dele.

function M.project_move(
    op: string,
    name: string,
    service_id: string?,
    done_message: string
): ()
    local project_id = Screens.selection_project.selected_project_id or ""
    local api = State.api
    if project_id == "" or name == "" or not api then
        return
    end
    local move_ok, move_response = api:rpc_checked {
        SecretMove = {
            project_id = project_id,
            service_id = service_id,
            name = name,
            op = op,
        },
    }
    if move_ok then
        toast { message = done_message .. name, kind = "success" }
        Stream.refresh_now()
    else
        toast { message = tostring(move_response), kind = "error" }
    end
end

-- Devolve o serviço de destino escolhido, ou avisa e devolve nil.
function M.target_service(): string?
    local service_id = MoveTarget.get()
    if service_id == "" then
        toast {
            message = i18n.tr(
                "Escolha antes o serviço de destino, no seletor do topo."
            ),
            kind = "warning",
        }
        return nil
    end
    return service_id
end

function M.project_secret_to_env(name: string): ()
    local confirmed = confirm {
        title = i18n.tr("Voltar para variável em claro?"),
        message = i18n.tr('O valor de "')
            .. name
            .. i18n.tr(
                '" deixa de ser cifrado e passa a aparecer em claro na '
                    .. "variável (e no estado versionado)."
            ),
        confirm_label = i18n.tr("Mover para variável"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    M.project_move(
        "SecretToEnv",
        name,
        nil,
        i18n.tr("Secret movido para variável: ")
    )
end

-- ── O nome de um secret do projeto, editado no lugar ────────────────────────
-- Sem botão "Renomear": o nome é um campo sem borda que renomeia (SecretRename
-- — o valor nunca passa pela tela) meio segundo depois da última tecla, como o
-- nome do projeto. Ver handlers/projects/secret_rows.luau.

-- Substituído pela linha editável com OK + confirmação (handlers/projects/env_rows.luau
-- e os handlers `*_env_row_*` logo abaixo), 2026-11-16. Fica comentado para
-- referência; pode ser apagado quando o desenho novo assentar. -- ── Edição no
-- lugar da chave/valor de uma variável ────────────────────────── -- O ✏️
-- (chave) e o ✎ (valor) da linha trocam o texto dela por um campo, na própria
-- posição da -- lista: nada é levado para um formulário no topo (numa lista
-- grande ele ficava fora da tela). -- Enter ou ✓ grava; ✕ desiste. Chave:
-- EnvKeyRename; valor: EnvValueSet (o valor nunca passa -- pela lista inteira,
-- só a variável editada). `ctx.env_edit_id` é "key:NOME" | "value:NOME".

-- local function env_row(raw: any, key: string): any?
--     local rows = raw
--     if type(raw) == "string" then
--         local ok, decoded = pcall(function()
--             return json.decode(raw)
--         end)
--         rows = ok and decoded or {}
--     end
--     for _, row in ipairs(rows or {}) do
--         if row.key == key then
--             return row
--         end
--     end
--     return nil
-- end

-- local function env_edit_start(scope: string, field: string, key: string): ()
--     local raw = (scope == "service") and ctx.service_env or ctx.project_env
--     local row = env_row(raw, key)
--     if row == nil then
--         return
--     end
--     local is_secret = row.kind == "secret"
--     local draft = key
--     if field == "value" then
--         -- Variável secret: o texto editável é a referência
--         -- (`secret:NOME`), nunca o valor cifrado.
--         draft = is_secret and ("secret:" .. tostring(row.secret_name))
--             or tostring(row.value)
--     end
--     ctx.env_edit_scope = scope
--     ctx.env_edit_id = field .. ":" .. key
--     ctx.env_edit_draft = draft
--     ctx.env_edit_was_secret = is_secret and "true" or "false"
-- end

-- function env_edit_cancel(): ()
--     ctx.env_edit_id = ""
--     ctx.env_edit_draft = ""
--     ctx.env_edit_scope = ""
--     ctx.env_edit_was_secret = "false"
-- end

-- function project_env_edit_key(key: string): ()
--     env_edit_start("project", "key", key)
-- end

-- function project_env_edit_value(key: string): ()
--     env_edit_start("project", "value", key)
-- end

-- function service_env_edit_key(key: string): ()
--     env_edit_start("service", "key", key)
-- end

-- function service_env_edit_value(key: string): ()
--     env_edit_start("service", "value", key)
-- end

-- function env_edit_apply(): ()
--     local api = State.api
--     local id = ctx.env_edit_id or ""
--     local scope = ctx.env_edit_scope or ""
--     local field, key = id:match("^(%a+):(.+)$")
--     if not api or field == nil or key == nil then
--         return
--     end
--     local is_service = scope == "service"
--     local project_id = is_service and (ctx.service_project_id or "")
--         or (ctx.selected_project_id or "")
--     local service_id = is_service and (ctx.selected_service or "") or nil
--     if project_id == "" or (is_service and service_id == "") then
--         return
--     end
--     local draft = ctx.env_edit_draft or ""
--     local was_secret = Helpers.is_true(ctx.env_edit_was_secret)
--     local ok, response
--     if field == "key" then
--         local to = Helpers.trim(draft)
--         if to == "" or to == key then
--             env_edit_cancel()
--             return
--         end
--         ok, response = api:rpc_checked {
--             EnvKeyRename = {
--                 project_id = project_id,
--                 service_id = service_id,
--                 from = key,
--                 to = to,
--             },
--         }
--     else
--         ok, response = api:rpc_checked {
--             EnvValueSet = {
--                 project_id = project_id,
--                 service_id = service_id,
--                 key = key,
--                 value = Helpers.env_value_from_draft(draft, was_secret),
--             },
--         }
--     end
--     if ok then
--         toast {
--             message = (field == "key") and (i18n.tr("Renomeado: ") .. key)
--                 or (i18n.tr("Valor salvo: ") .. key),
--             kind = "success",
--         }
--         env_edit_cancel()
--         if is_service then
--             Services.fetch_service_detail(service_id)
--         end
--         Stream.refresh_now()
--     else
--         -- Fica no modo de edição: o texto digitado não se perde numa
--         -- recusa do daemon.
--         toast { message = tostring(response), kind = "error" }
--     end
-- end

-- ── Ver o valor de um secret do PROJETO ─────────────────────────────────────
-- SecretReveal grava auditoria (quem, qual, quando; nunca o valor) e fica de
-- fora do MCP.

return M
