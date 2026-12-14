--!strict
local H = {}

local Protocol = require("../../scripts/types/protocol")
local Mod = require("../../scripts/handlers/services/services")

-- A trava do banco compartilhado: aceita vínculos novos de outros projetos?
function H.accept_links(accept: boolean): ()
    Mod.with_spec(function(spec: Protocol.ServiceSpec): ()
        if spec.shared ~= nil then
            spec.shared.accept_links = accept
        end
    end)
end

return {
    state = { switched = false },
    reset_on = { "owner", "server" },
    init = function(vm: ComponentsAcceptLinksToggleVm)
        vm.switched = vm.props.server == true
    end,
    commands = {
        flip = function(
            vm: ComponentsAcceptLinksToggleVm,
            checked: boolean | string
        )
            H.accept_links(checked == true or checked == "true")
        end,
    },
}
