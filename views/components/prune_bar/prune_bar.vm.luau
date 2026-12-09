--!strict
local Docker = require("../../scripts/handlers/docker")

return {
    state = { all_unused = false },
    commands = {
        clean = function(vm)
            if vm.props.kind == "images" then
                Docker.prune_images(vm.all_unused == true)
            else
                Docker.prune_volumes(vm.all_unused == true)
            end
        end,
    },
}
