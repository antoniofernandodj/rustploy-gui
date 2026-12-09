--!strict
-- deployments.vm.luau — os botões da tela; a lógica está nos handlers.

local function deployments(): any
    return require("../../scripts/handlers/services/detail/deployments")
end

local function releases(): any
    return require("../../scripts/handlers/services/detail/releases")
end

local function webhook(): any
    return require("../../scripts/handlers/services/detail/webhook")
end

return {
    state = {},
    commands = {
        deployment_logs = function(_vm, arg: any)
            deployments().deployment_logs(arg)
        end,
        delete_deployment = function(_vm, arg: any)
            deployments().delete_deployment(arg)
        end,
        release_compare = function(_vm, arg: any)
            releases().release_compare(arg)
        end,
        release_diff_close = function(_vm)
            releases().release_diff_close()
        end,
        release_rollback = function(_vm, arg: any)
            releases().release_rollback(arg)
        end,
        regenerate_webhook = function(_vm)
            webhook().regenerate_webhook()
        end,
    },
}
