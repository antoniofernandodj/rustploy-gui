--!strict
-- new_job_wizard.vm.luau — os passos do "Novo job": projeto, serviço gatilho e formulário.

local Screens = require("../../scripts/infra/screen_stores")
local H = {}

local function connection(vm: any): { api_url: string, api_token: string }
    return { api_url = vm.props.api_url or "", api_token = vm.props.api_token or "" }
end

-- A lista (JSON) de uma prop, já decodificada.
local function decode(list: any): { any }
    if type(list) == "table" then
        return list
    end
    if type(list) ~= "string" or list == "" then
        return {}
    end
    local ok, decoded = pcall(json.decode, list)
    return if ok and type(decoded) == "table" then decoded else {}
end

local Api = require("../../scripts/infra/net/api")
local Draft = require("../../scripts/domain/job_draft_env")

-- Os secrets que uma variável do rascunho pode usar, na ordem em que o daemon procura: serviço gatilho, projeto.
function H.draft_env_secret_options(
    connection: { api_url: string, api_token: string },
    project_id: string,
    service_id: string
): ()
    local url = connection.api_url
    local api = if url ~= "" then Api.new(url, connection.api_token) else nil
    local options = {}
    local seen: { [string]: boolean } = {}
    local function add(scope_service_id: string?, suffix: string): ()
        if not api then
            return
        end
        local ok, response = api:rpc {
            SecretList = { project_id = project_id, service_id = scope_service_id },
        }
        if ok and type(response) == "table" and type(response.SecretNames) == "table" then
            for _, name in ipairs(response.SecretNames) do
                if not seen[name] then
                    seen[name] = true
                    table.insert(options, { name = name, label = name .. suffix })
                end
            end
        end
    end
    if service_id ~= "" then
        add(service_id, i18n.tr(" (serviço)"))
    end
    add(nil, i18n.tr(" (projeto)"))
    Screens.new_job_env_add.new_job_env_secret_options = json.encode(json.array(options))
end

-- Zera o rascunho das variáveis e busca os secrets que o serviço escolhido empresta.
function H.draft_env_start(
    connection: { api_url: string, api_token: string },
    project_id: string,
    service_id: string
): ()
    Draft.reset()
    H.draft_env_secret_options(connection, project_id, service_id)
end

return {
    state = {
        step = "pick_project",
        project_id = "",
        project_name = "",
        service_id = "",
        service_name = "",
        services = "[]",
    },

    -- Aberta pela aba Jobs de um serviço: projeto e serviço gatilho já vêm.
    init = function(vm)
        if vm.props.preset_service_id ~= "" then
            vm.project_id = vm.props.preset_project_id
            vm.project_name = vm.props.preset_project_name
            vm.service_id = vm.props.preset_service_id
            vm.service_name = vm.props.preset_service_name
            vm.step = "form"
        end
    end,

    commands = {
        pick_project = function(vm, project_id: string)
            vm.project_id = project_id
            local name = ""
            for _, project in ipairs(decode(vm.props.projects)) do
                if project.id == project_id then
                    name = project.name
                end
            end
            vm.project_name = name

            local filtered = {}
            for _, service in ipairs(decode(vm.props.services_all)) do
                if service.project_id == project_id then
                    table.insert(filtered, service)
                end
            end
            -- `json.array`: um projeto sem serviços sairia `{}` (objeto), e o each do passo seguinte espera array.
            vm.services = json.encode(json.array(filtered))
            vm.step = "pick_service"
        end,

        pick_service = function(vm, service_id: string)
            vm.service_id = service_id
            local name = ""
            for _, service in ipairs(decode(vm.services)) do
                if service.id == service_id then
                    name = service.name
                end
            end
            vm.service_name = name
            vm.step = "form"
            H.draft_env_start(connection(vm), vm.project_id, service_id)
        end,

        -- Job 100% autônomo: sem serviço gatilho, só as env vars do projeto.
        pick_no_service = function(vm)
            vm.service_id = ""
            vm.service_name = i18n.tr("nenhum (autônomo)")
            vm.step = "form"
            H.draft_env_start(connection(vm), vm.project_id, "")
        end,

        back = function(vm)
            if vm.step == "form" then
                vm.step = "pick_service"
            elseif vm.step == "pick_service" then
                vm.step = "pick_project"
            end
        end,
    },
}
