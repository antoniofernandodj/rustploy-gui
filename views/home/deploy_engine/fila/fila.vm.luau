--!strict
-- fila.vm.luau — os botões de fila de deploys; a lógica está nos handlers.

local function deploy_queue(): any
    return require("../../../scripts/handlers/platform/deploy_queue")
end

return {
    state = {},
    commands = {
        queue_cancel = function(_vm, arg: any)
            deploy_queue().cancel(arg)
        end,
        queue_promote = function(_vm, arg: any)
            deploy_queue().promote(arg)
        end,
        queue_reorder = function(_vm, arg: any)
            deploy_queue().reorder(arg)
        end,
        queue_toggle_pause = function(_vm)
            deploy_queue().toggle_pause()
        end,
    },
}
