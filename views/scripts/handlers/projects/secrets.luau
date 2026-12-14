--!strict
--!nolint FunctionUnused
-- handlers/projects/secrets.luau — aba "Secrets" do projeto:
-- criar/sobrescrever e apagar valores cifrados, e o atalho "usar secret" da
-- aba Variáveis.
--
-- A UI é write-only DE PROPÓSITO: o daemon só devolve os NOMES (SecretList →
-- Response::SecretNames), nunca o blob cifrado, então não há o que exibir nem
-- como "editar" um valor — sobrescrever é salvar outro com o mesmo nome
-- (o SecretSet do daemon faz ON CONFLICT DO UPDATE). Ver docs/secrets.md.
--
-- A lista em si não é buscada aqui: vem no snapshot (`projects[].secrets`),
-- montada por handlers/shell/stream.luau no store `project_secrets`.

local Protocol = require("../../types/protocol")
local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local Helpers = require("../../support/helpers")
local Stream = require("../shell/stream")
local MoveTarget = require("./move_target")

-- Nomes atualmente conhecidos (do snapshot já renderizado), para saber se um
-- SecretSet cria ou substitui — o daemon não distingue os dois casos.
local function known_names(): { [string]: boolean }
    local names_set = {}
    local json_decode_ok, rows =
        Helpers.decode_list(Stores.add_env_form_shared.project_secrets)
    if json_decode_ok and type(rows) == "table" then
        for _, row in ipairs(rows) do
            names_set[tostring(row.name)] = true
        end
    end
    return names_set
end

local M = {}

function M.add_secret(name: string, value: string): boolean
    local project_id = Stores.selection_project.selected_project_id or ""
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
            .. i18n.tr(
                '" substituído — o novo valor vale no próximo deploy'
            )
    end
    toast { message = message, kind = "success" }
    Stream.refresh_now()
    return true
end

-- ── Movimentos (SecretMove) a partir do PROJETO ─────────────────────────────
-- O destino dos "↓ para o serviço" é o serviço escolhido no <select> do topo
-- da aba (scripts/move_target.luau); os outros movimentos não precisam dele.

function M.project_move(
    op: Protocol.SecretMoveOp,
    name: string,
    service_id: string?,
    done_message: string
): ()
    local project_id = Stores.selection_project.selected_project_id or ""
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

-- ── Ver o valor de um secret do PROJETO ─────────────────────────────────────
-- SecretReveal grava auditoria (quem, qual, quando; nunca o valor) e fica de
-- fora do MCP.

return M
