--!strict
-- service_card.vm.luau — os botões da tela; a lógica está nos handlers.

local function projects(): any
    return require("../../scripts/handlers/projects/projects")
end

local function bundle(): any
    return require("../../scripts/handlers/services/bundle")
end

local function copy(): any
    return require("../../scripts/handlers/services/detail/copy")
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
        open_export_window = function(_vm, arg: any)
            bundle().open_export_window(arg)
        end,
        copy_container_name = function(_vm, arg: any)
            copy().copy_container_name(arg)
        end,
        copy_container_id = function(_vm, arg: any)
            copy().copy_container_id(arg)
        end,
        open_service = function(_vm, arg: any)
            detail().open_service(arg)
        end,
        service_card_deploy = function(_vm, arg: any)
            lifecycle().service_card_deploy(arg)
        end,
        service_stop_id = function(_vm, arg: any)
            projects().service_stop_id(arg)
        end,
        stop_delete_service = function(_vm, arg: any)
            projects().stop_delete_service(arg)
        end,
    },
}
