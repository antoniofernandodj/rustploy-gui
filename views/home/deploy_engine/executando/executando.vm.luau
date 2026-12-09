--!strict
-- executando.vm.luau — os botões de deploys em execução; a lógica está nos handlers.

local function deploy_queue(): any
    return require("../../../scripts/handlers/platform/deploy_queue")
end

return {
    state = {},
    commands = {
        queue_cancel = function(_vm, arg: any)
            deploy_queue().cancel(arg)
        end,
        deploy_engine_open_detail = function(_vm, arg: any)
            deploy_queue().open_detail(arg)
        end,
        deploy_engine_close_detail = function(_vm)
            deploy_queue().close_detail()
        end,
    },
}
