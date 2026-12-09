--!strict
local Runtime = require("../../scripts/handlers/platform/runtime")

return {
    state = { all_unused = false },
    commands = {
        clean = function(vm)
            if vm.props.kind == "images" then
                Runtime.prune_images(vm.all_unused == true)
            else
                Runtime.prune_volumes(vm.all_unused == true)
            end
        end,
    },
}
