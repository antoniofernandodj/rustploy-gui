--!strict
--!nolint FunctionUnused
-- handlers/services/detail/execution_logs.luau — logs por execução (aba Logs).
-- Model da aba: fala com o daemon e abre as janelas de log; NÃO toca em store.
-- Quem guarda a lista e a seleção é o ViewModel da aba
-- (views/service/logs/logs.vm.luau), que passa o serviço e a conexão por
-- parâmetro.

local Protocol = require("../../../types/protocol")
local State = require("../../../infra/state")
local format = require("../../../presentation/format")

local M = {}

export type Target = {
    service_id: string,
    service_name: string,
    api_url: string,
    api_token: string,
}

-- A chave de uma execução na lista (o primeiro id curto de container).
function M.key_of(execution: any): string
    return tostring((execution.container_ids or {})[1] or "")
end

-- Lê `LogsExecutions` e separa a execução "atual" (a que a janela ao vivo
-- mostra) das passadas. Devolve as passadas e os ids de container da exibida.
function M.list(service_id: string): ({ Protocol.LogExecution }, { string })
    local past: { Protocol.LogExecution } = {}
    local shown_container_ids: { string } = {}
    local api = State.api
    if service_id == "" or not api then
        return past, shown_container_ids
    end
    local list_response = api:fetch {
        LogsExecutions = { service_id = service_id },
    }
    local executions = list_response and list_response.LogsExecutions
    if executions then
        local shown: Protocol.LogExecution? = nil
        for _, execution in ipairs(executions) do
            if execution.current then
                shown = execution
                break
            end
        end
        shown = shown or executions[1]
        if shown then
            shown_container_ids = shown.container_ids or {}
        end
        for _, execution in ipairs(executions) do
            if execution ~= shown then
                table.insert(past, execution)
            end
        end
    end
    return past, shown_container_ids
end

-- Janela só de uma execução passada: histórico daquela execução (com data e
-- hora), sem ao vivo.
function M.open_past(target_server: Target, target: any): ()
    local service_id = target_server.service_id
    local key = M.key_of(target)
    local api = State.api
    if service_id == "" or not api then
        return
    end
    local container_ids = target.container_ids or { key }
    local history_ok, history_response = api:rpc_checked {
        LogsHistory = {
            service_id = service_id,
            limit = 500,
            container_ids = container_ids,
        },
    }
    if
        not history_ok
        or type(history_response) ~= "table"
        or not history_response.LogsHistory
    then
        toast { message = tostring(history_response), kind = "error" }
        return
    end
    local history = history_response.LogsHistory
    local rows = format.history_rows(history.entries, nil)
    local more_before = history.next_before and tostring(history.next_before)
        or ""
    local service_label = if target_server.service_name ~= ""
        then target_server.service_name
        else service_id
    open_window {
        component = "log",
        size = "900 560",
        decorations = false,
        title = i18n.tr("Execução ")
            .. format.date_time_full(target.started_at)
            .. " — "
            .. (
                target_server.service_name ~= ""
                    and target_server.service_name
                or service_id
            ),
        resizable = true,
        data = {
            ["store.api.api_url"] = target_server.api_url,
            ["store.credential.api_token"] = target_server.api_token,
            ["store.log_window.log_window_title"] = i18n.tr("Logs · ")
                .. service_label
                .. " · "
                .. format.date_time_full(target.started_at)
                .. " → "
                .. format.date_time_full(target.ended_at),
            ["store.log_window.log_window_stream_url"] = "",
            ["store.log_window.log_window_seed"] = json.array(rows),
            ["store.log_window.log_window_service_id"] = service_id,
            ["store.log_window.log_window_has_more"] = more_before ~= "",
            ["store.log_window.log_window_more_before"] = more_before,
            ["store.log_window.log_window_container_ids"] = json.array(
                container_ids
            ),
            ["store.log_window.log_window_past"] = true,
        },
    }
end

-- Devolve true quando excluiu (o ViewModel recarrega a lista).
function M.delete(
    service_id: string,
    keys: { string },
    message: string
): boolean
    local api = State.api
    if service_id == "" or not api or #keys == 0 then
        return false
    end
    local confirmed = confirm {
        title = i18n.tr("Excluir logs?"),
        message = message,
        confirm_label = i18n.tr("Excluir"),
        destructive = true,
    }
    if not confirmed then
        return false
    end
    local delete_ok, delete_response = api:rpc_checked {
        LogsExecutionDelete = {
            service_id = service_id,
            container_ids = keys,
        },
    }
    if
        not delete_ok
        or type(delete_response) ~= "table"
        or not delete_response.LogsExecutionsDeleted
    then
        toast { message = tostring(delete_response), kind = "error" }
        return false
    end
    local done = delete_response.LogsExecutionsDeleted
    toast {
        message = tostring(done.deleted)
            .. i18n.tr(" execução(ões) excluída(s) · ")
            .. format.format_bytes(done.freed_bytes or 0)
            .. i18n.tr(" liberados"),
        kind = "success",
    }
    return true
end

-- Abre os "Logs de execução" — só a execução ATUAL (ou a mais recente, com o
-- serviço parado) — numa JANELA à parte (motor Glacier isolado e leve — ver
-- log_window.gv/.luau). Semeia a conexão, o serviço-alvo e o histórico FRESCO
-- via open_window({data}); a janela abre sua própria SSE (endpoint dedicado) e
-- rola os logs sem o custo de reavaliar a árvore inteira do app principal.
-- Sendo uma ação despachada, o `fetch` aqui funciona (ao contrário do init de
-- uma janela) — pegamos o histórico na hora para não haver vão entre o que
-- existe e o que a stream ao vivo entrega.
function M.open_live(target_server: Target): ()
    local service_id = target_server.service_id
    if service_id == "" then
        return
    end
    local seed = json.array({})
    local has_more = false
    local more_before = ""
    local api = State.api
    -- Quais containers pertencem à execução atual (atualiza também a lista de
    -- passadas).
    local _, container_ids = M.list(service_id)
    if api then
        -- Prefere o log GUARDADO (só desta execução, e dá "Carregar
        -- anteriores"); sem histórico (Compose, `[logs] enabled = false`), cai
        -- no log ao vivo do motor.
        local history_ok, history_response = api:rpc {
            LogsHistory = {
                service_id = service_id,
                limit = 500,
                container_ids = container_ids,
            },
        }
        local history = history_ok
                and type(history_response) == "table"
                and history_response.LogsHistory
            or nil
        if history and #(history.entries or {}) > 0 then
            local rows = format.history_rows(history.entries, nil)
            seed = json.array(rows)
            if history.next_before then
                has_more = true
                more_before = tostring(history.next_before)
            end
        else
            local logs_get_ok, logs_get_response = api:rpc {
                LogsGet = {
                    service_id = service_id,
                    tail = 500,
                },
            }
            if logs_get_ok and logs_get_response.Logs then
                seed = json.array(logs_get_response.Logs)
            end
        end
    end
    open_window {
        component = "log",
        size = "900 560",
        decorations = false,
        title = i18n.tr("Logs — ")
            .. (
                target_server.service_name ~= ""
                    and target_server.service_name
                or service_id
            ),
        resizable = true,
        data = {
            ["store.api.api_url"] = target_server.api_url,
            ["store.credential.api_token"] = target_server.api_token,
            ["store.log_window.log_window_title"] = i18n.tr("Logs · ")
                .. (
                    target_server.service_name ~= ""
                        and target_server.service_name
                    or service_id
                ),
            ["store.log_window.log_window_stream_url"] = "/api/services/"
                .. service_id
                .. "/logs",
            ["store.log_window.log_window_seed"] = seed,
            ["store.log_window.log_window_service_id"] = service_id,
            ["store.log_window.log_window_has_more"] = has_more,
            ["store.log_window.log_window_more_before"] = more_before,
            ["store.log_window.log_window_container_ids"] = json.array(
                container_ids
            ),
            ["store.log_window.log_window_past"] = false,
        },
    }
end

return M
