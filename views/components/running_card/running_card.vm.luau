--!strict
-- running_card.vm.luau — os botões da tela; a lógica está nos handlers.

local function projects(): any
    return require("../../scripts/handlers/projects/projects")
end

local function detail(): any
    return require("../../scripts/handlers/services/detail/detail")
end

local function lifecycle(): any
    return require("../../scripts/handlers/services/detail/lifecycle")
end

return {
    state = {},
    commands = {
        open_service = function(_vm, arg: any)
            detail().open_service(arg)
        end,
        running_deploy = function(_vm, arg: any)
            lifecycle().running_deploy(arg)
        end,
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
