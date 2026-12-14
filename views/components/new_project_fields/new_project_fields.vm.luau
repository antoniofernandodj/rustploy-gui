--!strict

local Stores = require("../../scripts/infra/screen_stores")
local Api = require("../../scripts/infra/net/api")
local Helpers = require("../../scripts/support/helpers")

local H = {}

function H.create(title: string, summary: string): ()
    local url = Stores.api.api_url or ""
    if url == "" then
        Stores.new_project_fields.set {
            new_project_error = i18n.tr(
                "sem conexão — reabra a janela pelo app"
            ),
        }
        return
    end
    local api = Api.new(url, Stores.credential.api_token)
    Stores.new_project_fields.set { new_project_error = "" }
    local name = Helpers.trim(title)
    local description = Helpers.trim(summary)
    Stores.new_project_fields.set {
        new_project_message = i18n.tr("criando…"),
        new_project_busy = true,
    }

    local project_create_ok, project_create_response = api:rpc_checked {
        ProjectCreate = {
            name = name,
            description = (description ~= "" and description or nil),
        },
    }
    Stores.new_project_fields.set { new_project_busy = false }
    if not project_create_ok then
        Stores.new_project_fields.set {
            new_project_message = "",
            new_project_error = "erro: " .. tostring(project_create_response),
        }
        return
    end

    local project = (
        type(project_create_response) == "table"
        and project_create_response.Project
    ) or {}
    broadcast("project_created", {
        id = project.id,
        name = project.name or name,
        description = project.description or description,
    })
    close_window()
end

return {
    store = Stores.new_project_fields,
    state = { project_title = "", summary = "", title_failure = "" },
    commands = {
        -- "Cancelar": fecha ESTA janela (close_window fecha a janela dona
        -- deste motor, sem depender de qual janela está em foco).
        cancel = function(_vm: ComponentsNewProjectFieldsVm)
            close_window()
        end,
        submit = function(vm: ComponentsNewProjectFieldsVm)
            local title = vm.project_title :: string
            if title:match("^%s*$") then
                vm.title_failure = i18n.tr("informe um nome")
                return
            end
            vm.title_failure = ""
            H.create(title, vm.summary)
        end,
    },
}
