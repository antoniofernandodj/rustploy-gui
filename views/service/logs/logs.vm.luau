--!strict
-- logs.vm.luau — a aba Logs: a lista "Execuções anteriores" e a seleção são do
-- ViewModel. Carrega no `init` (e de novo quando o serviço muda); o Model é
-- handlers/services/detail/execution_logs.luau, que não toca em store.

local Protocol = require("../../scripts/types/protocol")
local Rows = require("../../scripts/types/rows")
local Logs = require("../../scripts/handlers/services/detail/execution_logs")
local format = require("../../scripts/presentation/format")

-- Execuções passadas do serviço aberto (cru, como veio do daemon) e as chaves
-- marcadas.
local past_executions: { Protocol.LogExecution } = {}
local selected_executions: { [string]: boolean? } = {}

local function target(vm: ServiceLogsVm): Logs.Target
    return {
        service_id = tostring(vm.props.service_id or ""),
        service_name = tostring(vm.props.service_name or ""),
        api_url = tostring(vm.props.api_url or ""),
        api_token = tostring(vm.props.api_token or ""),
    }
end

local function render(vm: ServiceLogsVm): ()
    local selected_count = 0
    for _ in pairs(selected_executions) do
        selected_count += 1
    end
    vm.executions = json.array(
        format.log_execution_rows(past_executions, selected_executions)
    )
    vm.executions_visible = #past_executions > 0
    vm.selected_none = selected_count == 0
    vm.selected_label = i18n.tr("Limpar selecionados")
        .. " ("
        .. tostring(selected_count)
        .. ")"
end

local function reload(vm: ServiceLogsVm): ()
    past_executions = Logs.list(tostring(vm.props.service_id or ""))
    -- A seleção só vale para o que ainda existe (depois de excluir/limpar).
    local still_there: { [string]: boolean } = {}
    for _, execution in ipairs(past_executions) do
        local key = Logs.key_of(execution)
        if selected_executions[key] then
            still_there[key] = true
        end
    end
    selected_executions = still_there
    render(vm)
end

local function delete(vm: ServiceLogsVm, keys: { string }, message: string): ()
    if Logs.delete(tostring(vm.props.service_id or ""), keys, message) then
        reload(vm)
    end
end

return {
    state = {
        executions = json.array({}) :: { Rows.LogExecutionRow },
        executions_visible = false,
        selected_none = true,
        selected_label = "",
    },
    reset_on = { "service_id" },
    init = function(vm: ServiceLogsVm)
        past_executions = {}
        selected_executions = {}
        render(vm)
        reload(vm)
    end,
    commands = {
        log_exec_toggle = function(vm: ServiceLogsVm, key: string)
            selected_executions[key] = if selected_executions[key]
                then nil
                else true
            render(vm)
        end,
        log_exec_toggle_all = function(vm: ServiceLogsVm)
            local all_selected = true
            for _, execution in ipairs(past_executions) do
                if not selected_executions[Logs.key_of(execution)] then
                    all_selected = false
                end
            end
            selected_executions = {}
            if not all_selected then
                for _, execution in ipairs(past_executions) do
                    selected_executions[Logs.key_of(execution)] = true
                end
            end
            render(vm)
        end,
        log_exec_open = function(vm: ServiceLogsVm, key: string)
            for _, execution in ipairs(past_executions) do
                if Logs.key_of(execution) == key then
                    Logs.open_past(target(vm), execution)
                    return
                end
            end
        end,
        log_exec_delete = function(vm: ServiceLogsVm, key: string)
            delete(
                vm,
                { key },
                i18n.tr(
                    "O log desta execução será excluído e não poderá ser "
                        .. "recuperado."
                )
            )
        end,
        log_exec_delete_selected = function(vm: ServiceLogsVm)
            local keys: { string } = {}
            local total_bytes = 0
            for _, execution in ipairs(past_executions) do
                local key = Logs.key_of(execution)
                if selected_executions[key] then
                    table.insert(keys, key)
                    total_bytes += tonumber(execution.bytes) or 0
                end
            end
            delete(
                vm,
                keys,
                tostring(#keys)
                    .. i18n.tr(" execução(ões) (")
                    .. format.format_bytes(total_bytes)
                    .. i18n.tr(
                        ") serão excluídas e não poderão ser recuperadas."
                    )
            )
        end,
        open_logs_window = function(vm: ServiceLogsVm)
            Logs.open_live(target(vm))
            reload(vm)
        end,
    },
}
