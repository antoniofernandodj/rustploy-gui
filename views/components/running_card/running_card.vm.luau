--!strict
-- running_card.vm.luau — os botões da tela; a lógica está nos handlers.

local function projects(): any
    return require("../../scripts/handlers/projects/projects")
end

return {
    state = {},
    commands = {
        copy_webhook = function(_vm, arg: any)
            projects().copy_webhook(arg)
        end,
        running_toggle_reveal = function(_vm, arg: any)
            projects().running_toggle_reveal(arg)
        end,
        service_stop_id = function(_vm, arg: any)
            projects().service_stop_id(arg)
        end,
    },
}
