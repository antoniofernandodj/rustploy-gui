--!strict
local function volumes(): any
    return require("../../scripts/handlers/services/volumes")
end

return {
    state = { service = "", target = "" },
    reset_on = { "session" },
    commands = {
        volumes_adopt_cancel = function(_vm)
            volumes().volumes_adopt_cancel()
        end,
        mount = function(vm)
            require("../../scripts/handlers/services/volumes").adopt(
                vm.service,
                vm.target
            )
        end,
    },
}
