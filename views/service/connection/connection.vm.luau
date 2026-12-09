--!strict
-- connection.vm.luau — os botões da tela; a lógica está nos handlers.

local H = {}

local function copy(): any
    return require("../../scripts/handlers/services/detail/copy")
end

local Mod = require("../../scripts/handlers/services/services")

function H.shared_enable(): ()
    Mod.with_spec(function(spec: any): ()
        spec.shared = {}
    end)
end

function H.shared_disable(): ()
    if
        tonumber(ctx.service_shared_databases_count)
        and tonumber(ctx.service_shared_databases_count) > 0
    then
        toast {
            message = i18n.tr(
                "Remova os databases deste servidor antes de deixar de "
                    .. "compartilhar"
            ),
            kind = "warning",
        }
        return
    end
    Mod.with_spec(function(spec: any): ()
        spec.shared = nil
    end)
end

return {
    state = {},
    commands = {
        copy_ctx = function(_vm, arg: any)
            copy().copy_ctx(arg)
        end,
        shared_enable = function(_vm)
            H.shared_enable()
        end,
        shared_disable = function(_vm)
            H.shared_disable()
        end,
    },
}
