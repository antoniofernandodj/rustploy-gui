--!strict
-- service_card.vm.luau — os botões da tela; a lógica está nos handlers.

local function projects(): any
    return require("../../scripts/handlers/projects/projects")
end

return {
    state = {},
    commands = {
        service_stop_id = function(_vm, arg: any)
            projects().service_stop_id(arg)
        end,
        stop_delete_service = function(_vm, arg: any)
            projects().stop_delete_service(arg)
        end,
    },
}
