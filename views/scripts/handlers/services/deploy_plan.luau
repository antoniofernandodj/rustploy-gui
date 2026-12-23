--!strict
-- handlers/services/deploy_plan.luau — o diálogo com a ordem de um deploy e a
-- caixa "Pular" de cada serviço. A marcação é escrita pela própria caixa na
-- lista do store; quem perguntou a lê aqui, depois da escolha.

local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local Helpers = require("../../support/helpers")
local Protocol = require("../../types/protocol")

local M = {}

-- `note`: por que o serviço está (ou não) na fila.
export type Step = {
    service_id: string,
    service_name: string,
    status: string,
    note: string?,
}

export type Row = {
    id: string,
    label: string,
    is_skipped: boolean,
    can_skip: boolean,
}

--- Uma linha por serviço, na ordem da fila. Só o que entraria nela pode ser
--- pulado.
function M.rows(steps: { Step }): { Row }
    local rows: { Row } = json.array({})
    for position, step in ipairs(steps) do
        local label = tostring(position) .. ". " .. tostring(step.service_name)
        if step.note then
            label ..= " · " .. step.note
        end
        local is_queued = step.status == "Queued"
        if not is_queued then
            label ..= i18n.tr(" (fora da fila)")
        end
        table.insert(rows, {
            id = tostring(step.service_id or ""),
            label = label,
            is_skipped = false,
            can_skip = is_queued,
        })
    end
    return rows
end

--- Os ids marcados para pular, e se ainda sobra algo para deployar.
local function read_choice(): ({ string }, boolean)
    local skipped: { string } = {}
    local has_any = false
    for _, row in ipairs(Stores.deploy_plan.deploy_plan_rows) do
        if Helpers.is_true(row.is_skipped) then
            table.insert(skipped, row.id)
        elseif row.can_skip then
            has_any = true
        end
    end
    return json.array(skipped), has_any
end

--- Mostra o diálogo e espera. Devolve o botão escolhido (nil = desistiu) e os
--- serviços a pular.
function M.ask(
    dialog: string,
    steps: { Step },
    data: { [string]: string }?
): (string?, { string })
    Stores.deploy_plan.set { deploy_plan_rows = M.rows(steps) }
    local choice = open_dialog(dialog, data or {})
    local skipped, has_any = read_choice()
    if (choice == "aceitar" or choice == "accept") and not has_any then
        toast {
            message = i18n.tr(
                "Nada para deployar: todos os serviços foram pulados"
            ),
            kind = "info",
        }
        return nil, {}
    end
    return choice, skipped
end

--- Um daemon antigo ignora `skip` e faria deploy do que se mandou pular. O
--- plano pedido com `skip` mostra se ele entende: os marcados voltam fora da
--- fila. Avisa e devolve false quando não.
function M.can_skip(
    plan_command: Protocol.Command,
    skipped: { string }
): boolean
    local api = State.api
    if not api then
        return false
    end
    if #skipped == 0 then
        return true
    end
    local ok, response = api:rpc_checked(plan_command)
    if not ok or not response.DeployBatch then
        toast { message = tostring(response), kind = "error" }
        return false
    end
    for _, item in ipairs(response.DeployBatch) do
        if
            table.find(skipped, item.service_id)
            and item.status == "Queued"
        then
            toast {
                message = i18n.tr(
                    "Este daemon ainda não sabe pular serviços: atualize-o "
                        .. "para usar essa opção. Nada foi deployado."
                ),
                kind = "error",
            }
            return false
        end
    end
    return true
end

return M
