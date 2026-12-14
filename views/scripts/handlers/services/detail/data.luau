--!strict
--!nolint FunctionUnused
-- handlers/services/detail/data.luau — dados do serviço (aba Dados). Parte de
-- handlers/services/services.luau (a fachada); as funções ficam em `M`
-- (detail/hub.luau), a tabela única que os consumidores e os testes enxergam.

local Stores = require("../../../infra/screen_stores")
local State = require("../../../infra/state")
local ServiceBackup = require("../service_backup")
local M = require("hub")

function M.data_reset(): ()
    ServiceBackup.reset()
    Stores.dados.set {
        data_parts_text = "",
        data_blocked = "",
        data_notes_text = "",
        data_can_export = false,
        data_encrypt = false,
        data_file_name = "",
    }
    State.session.data_file_path = ""
    Stores.dados.set {
        data_preview_text = "",
        data_result_text = "",
        data_message = "",
    }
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
    local service_id = Stores.selection_service.selected_service or ""
    if not api or service_id == "" then
        return
    end
    local ok, response = api:rpc_checked {
        ServiceDataPlan = { service_id = service_id },
    }
    if not ok or type(response) ~= "table" or not response.ServiceDataPlan then
        Stores.dados.set { data_message = tostring(response) }
        return
    end
    ServiceBackup.load(true)
    local plan = response.ServiceDataPlan
    Stores.dados.set("data_parts_text", M.data_parts_text(plan.parts))
    Stores.dados.set {
        data_blocked = plan.blocked or "",
        data_notes_text = table.concat(plan.notes or {}, "\n"),
        data_encrypt = plan.encrypt_default and true or false,
    }
    Stores.dados.set(
        "data_export_session",
        (tonumber(Stores.dados.data_export_session) or 0) + 1
    )
    Stores.dados.set {
        data_can_export = (plan.blocked == nil and #(plan.parts or {}) > 0)
                and true
            or false,
    }
end

return M
