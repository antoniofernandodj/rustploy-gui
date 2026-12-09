--!strict
-- volumes.vm.luau — os botões da tela; a lógica está nos handlers.

local H = {}

local function volumes(): any
    return require("../../scripts/handlers/services/volumes")
end

local Mod = require("../../scripts/handlers/services/volumes")
local State = require("../../scripts/infra/state")

function H.application_service_options(): { any }
    local options = {}
    local snap = State.snap
    for _, pair in ipairs((snap and snap.services) or {}) do
        local service = pair.service
        if service.spec.source.Compose == nil then
            table.insert(options, {
                id = service.id,
                label = service.spec.name
                    .. " ("
                    .. (pair.project_name or "")
                    .. ")",
            })
        end
    end
    table.sort(options, function(left: any, right: any)
        return left.label < right.label
    end)
    return options
end

function H.volumes_refresh(): ()
    Mod.load()
end

function H.volumes_adopt(volume_name: string): ()
    ctx.volumes_adopt_open = true
    ctx.volumes_adopt_name = volume_name
    ctx.volumes_adopt_title =
        string.format(i18n.tr("Adotar %s num serviço"), volume_name)
    ctx.volumes_adopt_service_options =
        json.array(H.application_service_options())
    ctx.volumes_adopt_session = (tonumber(ctx.volumes_adopt_session) or 0) + 1
end

return {
    state = {},
    commands = {
        volumes_refresh = function(_vm)
            H.volumes_refresh()
        end,
        volumes_adopt = function(_vm, arg: any)
            H.volumes_adopt(arg)
        end,
        volumes_remove = function(_vm, arg: any)
            volumes().volumes_remove(arg)
        end,
    },
}
