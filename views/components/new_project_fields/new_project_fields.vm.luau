--!strict

local Api = require("../../scripts/infra/net/api")
local Helpers = require("../../scripts/support/helpers")

local H = {}

function H.create(title: string, summary: string): ()
    local url = ctx.api_url or ""
    if url == "" then
        ctx.new_project_error =
            i18n.tr("sem conexão — reabra a janela pelo app")
        return
    end
    local api = Api.new(url, ctx.api_token)
    ctx.new_project_error = ""
    local name = Helpers.trim(title)
    local description = Helpers.trim(summary)
    ctx.new_project_message = i18n.tr("criando…")
    ctx.new_project_busy = true

    local project_create_ok, project_create_response = api:rpc_checked {
        ProjectCreate = {
            name = name,
            description = (description ~= "" and description or nil),
        },
    }
    ctx.new_project_busy = false
    if not project_create_ok then
        ctx.new_project_message = ""
        ctx.new_project_error = "erro: " .. tostring(project_create_response)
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
    state = { project_title = "", summary = "", title_failure = "" },
    commands = {
        submit = function(vm)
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
