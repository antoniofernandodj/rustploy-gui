--!strict
local function environments(): any
    return require("../../scripts/handlers/projects/environments")
end

return {
    state = {
        typed = "",
        delete_volumes = false,
    },
    reset_on = { "session" },
    commands = {
        environment_destroy_cancel = function(_vm)
            environments().environment_destroy_cancel()
        end,
        confirm_destroy = function(vm)
            require("../../scripts/handlers/projects/environments").destroy(
                vm.typed,
                vm.delete_volumes
            )
        end,
    },
}
