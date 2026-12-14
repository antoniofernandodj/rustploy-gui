--!strict
local Stores = require("../../scripts/infra/screen_stores")
local H = {}

local Mod = require("../../scripts/handlers/projects/environments")
local State = require("../../scripts/infra/state")
local Stream = require("../../scripts/handlers/shell/stream")
local Projects = require("../../scripts/handlers/projects/projects")

function H.environment_destroy_cancel(): ()
    Stores.project_environments.set { environment_destroy_open = false }
end

function H.destroy(typed_text: string, delete_volumes: boolean): ()
    local api = State.api
    local name = Stores.project_environments.environment_destroy_name or ""
    local typed = typed_text:match("^%s*(.-)%s*$") or ""
    if not api then
        return
    end
    if typed ~= name then
        toast {
            message = string.format(
                i18n.tr("Digite o nome do ambiente (%s) para confirmar."),
                name
            ),
            kind = "error",
        }
        return
    end
    local destroyed_here = State.session.environment_destroy_project_id
        == Stores.selection_project.selected_project_id
    local destroy_ok, destroy_response = api:rpc_checked {
        EnvironmentDestroy = {
            project_id = State.session.environment_destroy_project_id,
            confirm_name = typed,
            delete_volumes = delete_volumes,
        },
    }
    if not destroy_ok then
        toast { message = tostring(destroy_response), kind = "error" }
        return
    end
    Stores.project_environments.set { environment_destroy_open = false }
    toast {
        message = string.format(i18n.tr("ambiente %s destruído"), name),
        kind = "success",
    }
    Stream.refresh_now()
    if destroyed_here then
        local origin_id = State.session.environment_origin_project_id or ""
        if origin_id ~= "" then
            Projects.open_project(origin_id)
            return
        end
    end
    Mod.load()
end

return {
    store = Stores.destroy_environment,
    state = {
        typed = "",
        delete_volumes = false,
    },
    reset_on = { "session" },
    commands = {
        environment_destroy_cancel = function(_vm: ShellDestroyEnvironmentVm)
            H.environment_destroy_cancel()
        end,
        confirm_destroy = function(vm: ShellDestroyEnvironmentVm)
            H.destroy(vm.typed, vm.delete_volumes)
        end,
    },
}
