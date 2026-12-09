--!strict
local H = {}



function H.owner_of(scope: string): any
    if scope == "project" then
        return require("../projects/projects")
    elseif scope == "service" then
        return require("../services/services")
    end
    return require("./job_env_core")
end

function H.import(scope: string, text: string): ()
    H.owner_of(scope).import_text(text)
end

function H.cancel(scope: string): ()
    H.owner_of(scope).cancel_text()
end

return {
    state = { typed = "" },
    reset_on = { "owner", "server", "revision" },
    init = function(vm)
        vm.typed = vm.props.server
    end,
    commands = {
        save = function(vm)
            H.import(vm.props.scope, vm.typed)
        end,
        cancel = function(vm)
            vm.typed = vm.props.server
            H.cancel(vm.props.scope)
        end,
    },
}
