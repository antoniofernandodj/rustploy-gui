--!strict
-- logs.vm.luau — os botões da tela; a lógica está nos handlers.

local H = {}

local function execution_logs(): any
    return require("../../scripts/handlers/services/detail/execution_logs")
end

local Mod = require("../../scripts/handlers/services/services")

function H.log_exec_delete(key: string): ()
    Mod.delete_log_executions(
        { key },
        i18n.tr(
            "O log desta execução será excluído e não poderá ser recuperado."
        )
    )
end

return {
    state = {},
    commands = {
        log_exec_toggle = function(_vm, arg: any)
            execution_logs().log_exec_toggle(arg)
        end,
        log_exec_toggle_all = function(_vm)
            execution_logs().log_exec_toggle_all()
        end,
        log_exec_open = function(_vm, arg: any)
            execution_logs().log_exec_open(arg)
        end,
        log_exec_delete = function(_vm, arg: any)
            H.log_exec_delete(arg)
        end,
        log_exec_delete_selected = function(_vm)
            execution_logs().log_exec_delete_selected()
        end,
        open_logs_window = function(_vm)
            execution_logs().open_logs_window()
        end,
    },
}
