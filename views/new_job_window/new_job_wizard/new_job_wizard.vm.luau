--!strict
-- new_job_wizard.vm.luau — os passos do "Novo job": projeto, serviço gatilho e
-- formulário.

local Stores = require("../../scripts/infra/screen_stores")
local Format = require("../../scripts/presentation/format")
local H = {}

local function connection(
    _vm: NewJobWindowNewJobWizardVm
): { api_url: string, api_token: string }
    return {
        api_url = Stores.api.api_url or "",
        api_token = Stores.credential.api_token or "",
    }
end

-- Um projeto ou serviço das listas do wizard (serviço traz `project_id`).
type Choice = { id: string, name: string, project_id: string? }

-- Uma lista do store (o JSON semeado, ou a tabela do padrão), já decodificada.
local function decode(list: unknown): { Choice }
    local value: unknown = list
    if type(list) == "string" then
        local ok, decoded = pcall(json.decode, list)
        value = if ok then decoded else nil
    end
    return if type(value) == "table" then value :: { Choice } else {}
end

local Api = require("../../scripts/infra/net/api")
local Draft = require("../../scripts/domain/job_draft_env")

-- Os secrets que uma variável do rascunho pode usar, na ordem em que o daemon
-- procura: serviço gatilho, projeto.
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
            SecretList = {
                project_id = project_id,
                service_id = scope_service_id,
            },
        }
        if
            ok
            and type(response) == "table"
            and type(response.SecretNames) == "table"
        then
            for _, name in ipairs(response.SecretNames) do
                if not seen[name] then
                    seen[name] = true
                    table.insert(
                        options,
                        { name = name, label = name .. suffix }
                    )
                end
            end
        end
    end
    if service_id ~= "" then
        add(service_id, i18n.tr(" (serviço)"))
    end
    add(nil, i18n.tr(" (projeto)"))
    Stores.new_job_env_add.set {
        new_job_env_secret_options = json.encode(json.array(options)),
    }
end

-- Zera o rascunho das variáveis e busca os secrets que o serviço escolhido
-- empresta.
function H.draft_env_start(
    connection: { api_url: string, api_token: string },
    project_id: string,
    service_id: string
): ()
    Draft.reset()
    H.draft_env_secret_options(connection, project_id, service_id)
end

return {
    -- `new_job_window`: catálogos e preset semeados pelo pai;
    -- `api`/`credential` chegam ao JobForm do último passo.
    store = Stores.of(Stores.new_job_window, Stores.api, Stores.credential),
    state = {
        step = "pick_project",
        project_id = "",
        project_name = "",
        service_id = "",
        service_name = "",
        services = "[]",
    },

    init = function(vm: NewJobWindowNewJobWizardVm)
        -- Variáveis do job novo (domain/job_draft_env.luau): publicadas já
        -- aqui para o markup nunca ler chave inexistente.
        Stores.new_job_env_add.set {
            new_job_env_secret_options = json.array({}),
        }
        Stores.job_form.set {
            new_job_env_rows = json.array({}),
            new_job_env_count = 0,
            new_job_env_stamp = 0,
        }
        Stores.job_form_shared.set("weekdays", Format.weekdays())

        -- Aberta pela aba Jobs de um serviço: projeto, serviço gatilho e os
        -- secrets dele já vêm.
        local preset = Stores.new_job_window
        -- O `each` do primeiro passo lê o campo pela chave crua: grava-o.
        preset.set("new_job_projects", preset.new_job_projects)
        if preset.new_job_preset_service_id ~= "" then
            vm.project_id = preset.new_job_preset_project_id
            vm.project_name = preset.new_job_preset_project_name
            vm.service_id = preset.new_job_preset_service_id
            vm.service_name = preset.new_job_preset_service_name
            vm.step = "form"
            Stores.new_job_env_add.set(
                "new_job_env_secret_options",
                preset.new_job_preset_secret_options
            )
        end
    end,

    commands = {
        pick_project = function(
            vm: NewJobWindowNewJobWizardVm,
            project_id: string
        )
            vm.project_id = project_id
            local name = ""
            for _, project in
                ipairs(decode(Stores.new_job_window.new_job_projects))
            do
                if project.id == project_id then
                    name = project.name
                end
            end
            vm.project_name = name

            local filtered = {}
            for _, service in
                ipairs(decode(Stores.new_job_window.new_job_services))
            do
                if service.project_id == project_id then
                    table.insert(filtered, service)
                end
            end
            -- `json.array`: um projeto sem serviços sairia `{}` (objeto), e o
            -- each do passo seguinte espera array.
            vm.services = json.encode(json.array(filtered))
            vm.step = "pick_service"
        end,

        pick_service = function(
            vm: NewJobWindowNewJobWizardVm,
            service_id: string
        )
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
        pick_no_service = function(vm: NewJobWindowNewJobWizardVm)
            vm.service_id = ""
            vm.service_name = i18n.tr("nenhum (autônomo)")
            vm.step = "form"
            H.draft_env_start(connection(vm), vm.project_id, "")
        end,

        back = function(vm: NewJobWindowNewJobWizardVm)
            if vm.step == "form" then
                vm.step = "pick_service"
            elseif vm.step == "pick_service" then
                vm.step = "pick_project"
            end
        end,
    },
}
