--!strict
-- new_service.vm.luau — os botões da tela; a lógica está nos handlers.

local function wizard(): any
    return require("../scripts/handlers/services/wizard")
end

return {
    state = {},
    commands = {
        new_service_cancel = function(_vm)
            wizard().new_service_cancel()
        end,
        new_service_back = function(_vm)
            wizard().new_service_back()
        end,
        new_service_kind = function(_vm, arg: any)
            wizard().new_service_kind(arg)
        end,
        new_service_database = function(_vm, arg: any)
            wizard().new_service_database(arg)
        end,
        new_service_storage = function(_vm, arg: any)
            wizard().new_service_storage(arg)
        end,
        new_service_broker = function(_vm, arg: any)
            wizard().new_service_broker(arg)
        end,
        new_service_pick_template = function(_vm, arg: any)
            wizard().new_service_pick_template(arg)
        end,
    },
}
