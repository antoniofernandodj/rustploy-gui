--!strict
--!nolint FunctionUnused
-- handlers/services/detail/data.luau — dados do serviço (aba Dados).
-- Parte de handlers/services/services.luau (a fachada); as funções ficam em `M`
-- (detail/hub.luau), a tabela única que os consumidores e os testes enxergam.

local State = require("../../../infra/state")
local ServiceBackup = require("../service_backup")
local M = require("hub")

function M.data_reset(): ()
    ServiceBackup.reset()
    ctx.data_parts_text = ""
    ctx.data_blocked = ""
    ctx.data_notes_text = ""
    ctx.data_can_export = false
    ctx.data_encrypt = false
    ctx.data_file_name = ""
    State.session.data_file_path = ""
    ctx.data_preview_text = ""
    ctx.data_result_text = ""
    ctx.data_message = ""
end

--- Texto das partes do plano: uma por linha, `BD`/`VOL` na frente.
function M.data_parts_text(parts: { any }): string
    local lines: { string } = {}
    for _, part in ipairs(parts or {}) do
        local label = if part.kind == "database" then "BD " else "VOL "
        table.insert(lines, label .. tostring(part.name))
    end
    return table.concat(lines, "\n")
end

--- Abre a aba: pede o plano (só metadados) e mostra o que um export levaria.
function M.data_load(): ()
    M.data_reset()
    local api = State.api
    local service_id = ctx.selected_service or ""
    if not api or service_id == "" then
        return
    end
    local ok, response = api:rpc_checked {
        ServiceDataPlan = { service_id = service_id },
    }
    if not ok or type(response) ~= "table" or not response.ServiceDataPlan then
        ctx.data_message = tostring(response)
        return
    end
    ServiceBackup.load(true)
    local plan = response.ServiceDataPlan
    ctx.data_parts_text = M.data_parts_text(plan.parts)
    ctx.data_blocked = plan.blocked or ""
    ctx.data_notes_text = table.concat(plan.notes or {}, "\n")
    ctx.data_encrypt = plan.encrypt_default and true or false
    ctx.data_export_session = (tonumber(ctx.data_export_session) or 0) + 1
    ctx.data_can_export = (plan.blocked == nil and #(plan.parts or {}) > 0)
            and true
        or false
end

return M
