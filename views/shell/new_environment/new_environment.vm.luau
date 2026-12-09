--!strict
local H = {}

local Mod = require("../../scripts/handlers/projects/environments")
local State = require("../../scripts/infra/state")
local Stream = require("../../scripts/handlers/shell/stream")

function H.create(typed_name: string): boolean
    local api = State.api
    local project = Mod.open_project_record()
    local name = typed_name:match("^%s*(.-)%s*$") or ""
    if not api or not project or name == "" then
        return false
    end
    local create_ok, create_response = api:rpc_checked {
        EnvironmentCreate = { project_id = project.id, name = name },
    }
    if create_ok then
        toast {
            message = string.format(i18n.tr("ambiente %s criado"), name),
            kind = "success",
        }
        Stream.refresh_now()
        Mod.load()
        return true
    end
    toast { message = tostring(create_response), kind = "error" }
    return false
end

return {
    state = { name = "" },
    commands = {
        create = function(vm)
            if
                H.create(vm.name)
            then
                vm:reset("name")
            end
        end,
    },
}
