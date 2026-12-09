--!strict
local H = {}


local Mod = require("../../scripts/handlers/services/services")

-- A trava do banco compartilhado: aceita vínculos novos de outros projetos?
function H.accept_links(accept: boolean): ()
    Mod.with_spec(function(spec: any): ()
        if spec.shared ~= nil then
            spec.shared.accept_links = accept
        end
    end)
end

return {
    state = { switched = false },
    reset_on = { "owner", "server" },
    init = function(vm)
        vm.switched = tostring(vm.props.server) == "true"
    end,
    commands = {
        flip = function(vm, checked: any)
            H.accept_links(checked == true or checked == "true")
        end,
    },
}
