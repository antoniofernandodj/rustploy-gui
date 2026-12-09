--!strict
-- handlers/projects/env_row_save.luau — grava uma variável editada no lugar na aba
-- Variáveis do projeto ou na Environment do serviço (a linha é o ViewModel
-- components/env_row.vm.luau, que já confirmou com a pessoa). Primeiro o valor
-- (EnvValueSet, que ainda acha a variável pelo nome antigo), depois a chave
-- (EnvKeyRename). O do job é o `row_apply` de job_env_core.luau.

local State = require("../../infra/state")
local Stream = require("../shell/stream")
local Services = require("../services/services")

local M = {}

-- Devolve se gravou tudo (numa recusa o toast já foi mostrado).
function M.row_apply(
    scope: string,
    key: string,
    rename_to: string?,
    new_value: any?
): boolean
    local api = State.api
    local is_service = scope == "service"
    local project_id = is_service and (ctx.service_project_id or "")
        or (ctx.selected_project_id or "")
    local service_id = is_service and (ctx.selected_service or "") or nil
    if not api or project_id == "" or (is_service and service_id == "") then
        return false
    end
    if new_value ~= nil then
        local value_ok, value_response = api:rpc_checked {
            EnvValueSet = {
                project_id = project_id,
                service_id = service_id,
                key = key,
                value = new_value,
            },
        }
        if not value_ok then
            toast { message = tostring(value_response), kind = "error" }
            return false
        end
    end
    if rename_to ~= nil then
        local rename_ok, rename_response = api:rpc_checked {
            EnvKeyRename = {
                project_id = project_id,
                service_id = service_id,
                from = key,
                to = rename_to,
            },
        }
        if not rename_ok then
            -- O valor (se mudou) já foi gravado; a chave nova fica por gravar.
            toast { message = tostring(rename_response), kind = "error" }
            if is_service and service_id then
                Services.fetch_service_detail(service_id)
            end
            Stream.refresh_now()
            return false
        end
    end
    toast {
        message = i18n.tr("Variável salva: ") .. (rename_to or key),
        kind = "success",
    }
    if is_service and service_id then
        Services.fetch_service_detail(service_id)
    end
    Stream.refresh_now()
    return true
end

return M
