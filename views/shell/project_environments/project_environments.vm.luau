--!strict
-- project_environments.vm.luau — os botões da tela; a lógica está nos
-- handlers.

local Stores = require("../../scripts/infra/screen_stores")
local State = require("../../scripts/infra/state")
local H = {}

local Mod = require("../../scripts/handlers/projects/environments")
local Projects = require("../../scripts/handlers/projects/projects")

function H.environment_open(project_id: string): ()
    Projects.open_project(project_id)
end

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

function H.open_destroy(project_id: string, name: string): ()
    Stores.project_environments.set { environment_destroy_open = true }
    Stores.project_environments.set(
        "environment_destroy_session",
        (
            tonumber(Stores.project_environments.environment_destroy_session)
            or 0
        ) + 1
    )
    State.session.environment_destroy_project_id = project_id
    Stores.project_environments.set("environment_destroy_name", name)
    Stores.destroy_environment.set {
        environment_destroy_title = string.format(
            i18n.tr("Destruir o ambiente %s"),
            name
        ),
        environment_destroy_hint = string.format(
            i18n.tr(
                "Para e apaga todos os serviços, jobs e rotas deste ambiente, e o "
                    .. "projeto. "
                    .. "A origem não é tocada. Para confirmar, digite o nome do "
                    .. "ambiente: %s"
            ),
            name
        ),
    }
end

function H.environment_destroy_here(): ()
    local project_id = State.session.environment_here_project_id or ""
    if project_id ~= "" then
        H.open_destroy(project_id, State.session.environment_here_name or "")
    end
end

function H.environment_destroy_ask(project_id: string): ()
    local list = json.decode(
        Stores.project_environments.environment_list or "[]"
    ) or {}
    for _, environment in ipairs(list) do
        if environment.project_id == project_id then
            H.open_destroy(project_id, environment.name)
            return
        end
    end
end

return {
    store = Stores.project_environments,
    state = {},
    commands = {
        environment_open = function(
            _vm: ShellProjectEnvironmentsVm,
            arg: string
        )
            H.environment_open(arg)
        end,
        environment_open_origin = function(_vm: ShellProjectEnvironmentsVm)
            H.environment_open_origin()
        end,
        environment_refresh = function(_vm: ShellProjectEnvironmentsVm)
            H.environment_refresh()
        end,
        environment_promote_to_origin = function(
            _vm: ShellProjectEnvironmentsVm,
            arg: string
        )
            H.environment_promote_to_origin(arg)
        end,
        environment_bring_from_origin = function(
            _vm: ShellProjectEnvironmentsVm,
            arg: string
        )
            H.environment_bring_from_origin(arg)
        end,
        environment_destroy_here = function(_vm: ShellProjectEnvironmentsVm)
            H.environment_destroy_here()
        end,
        environment_destroy_ask = function(
            _vm: ShellProjectEnvironmentsVm,
            arg: string
        )
            H.environment_destroy_ask(arg)
        end,
    },
}
