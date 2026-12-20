--!strict
-- environment_compare.vm.luau — os botões da tela; a lógica está nos
-- handlers.

local Stores = require("../../scripts/infra/screen_stores")
local State = require("../../scripts/infra/state")
local H = {}

local Mod = require("../../scripts/handlers/projects/environments")
local Projects = require("../../scripts/handlers/projects/projects")

function H.environment_open_origin(): ()
    local origin_id = State.session.environment_origin_project_id or ""
    if origin_id ~= "" then
        Projects.open_project(origin_id)
    end
end

function H.environment_refresh(): ()
    Mod.load()
end

function H.environment_promote_to_origin(index_text: string): ()
    Mod.promote(index_text, "origin")
end

function H.environment_bring_from_origin(index_text: string): ()
    Mod.promote(index_text, "environment")
end

function H.environment_destroy_here(): ()
    local project_id = State.session.environment_here_project_id or ""
    if project_id ~= "" then
        Mod.open_destroy(project_id, State.session.environment_here_name or "")
    end
end

return {
    store = Stores.of(Stores.project_environments, Stores.destroy_environment),
    state = {},
    commands = {
        environment_open_origin = function(_vm: ShellEnvironmentCompareVm)
            H.environment_open_origin()
        end,
        environment_refresh = function(_vm: ShellEnvironmentCompareVm)
            H.environment_refresh()
        end,
        environment_promote_to_origin = function(
            _vm: ShellEnvironmentCompareVm,
            arg: string
        )
            H.environment_promote_to_origin(arg)
        end,
        environment_bring_from_origin = function(
            _vm: ShellEnvironmentCompareVm,
            arg: string
        )
            H.environment_bring_from_origin(arg)
        end,
        environment_destroy_here = function(_vm: ShellEnvironmentCompareVm)
            H.environment_destroy_here()
        end,
    },
}
