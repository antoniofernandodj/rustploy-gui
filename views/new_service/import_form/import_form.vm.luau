--!strict
local Protocol = require("../../scripts/types/protocol")
local Api = require("../../scripts/infra/net/api")
local Stores = require("../../scripts/infra/screen_stores")
local H = {}

local State = require("../../scripts/infra/state")
local Helpers = require("../../scripts/support/helpers")

type Warning = { text: string }
type ProviderRow = { id: string, label: string, mark: string }
type ProjectEnvRow = {
    key: string,
    info: string,
    can_choose: boolean,
    choice: string,
}

-- Escolhas e valores digitados sobrevivem às re-análises (o relatório muda,
-- as decisões do usuário não).
local choices: { [string]: Protocol.ProjectEnvChoice } = {}

local status: { Protocol.ProjectEnvStatus } = {}

local service_values: { [string]: string } = {}

local project_values: { [string]: string } = {}

local secret_vals: { [string]: string } = {}

-- Git providers deste servidor (carregados sob demanda)
local providers: { { id: string, label: string } }? = nil

local STATE_LABEL: { [string]: string } = {
    New = "nova",
    Same = "igual",
    Conflict = "em conflito",
}

local CHOICE_LABEL: { [string]: string } = {
    Overwrite = "sobrescrever a do projeto",
    ServiceOnly = "só neste serviço",
    Ignore = "não trazer",
}

function H.choice_label(
    status_entry: Protocol.ProjectEnvStatus,
    choice: string
): string
    if choice == "Keep" then
        return status_entry.state == "New" and i18n.tr("criar no projeto")
            or i18n.tr("manter a do projeto")
    end
    return i18n.tr(CHOICE_LABEL[choice] or choice)
end

function H.options_for(
    status_entry: Protocol.ProjectEnvStatus
): { Protocol.ProjectEnvChoice }
    if status_entry.state == "Conflict" then
        return { "Keep", "Overwrite", "ServiceOnly", "Ignore" }
    end
    return { "Keep", "ServiceOnly", "Ignore" }
end

-- "CHAVE=valor" por linha ⇄ tabela. Texto pré-preenchido com as chaves que
-- faltam, o usuário só completa o valor.
function H.parse_key_value_lines(
    text: string?,
    target: { [string]: string }
): ()
    for line in string.gmatch((text or "") .. "\n", "([^\n]*)\n") do
        local key, value = line:match("^%s*([^=%s]+)%s*=(.*)$")
        if key then
            target[key] = Helpers.trim(value)
        end
    end
end

function H.key_value_text(
    keys: { string },
    values_by_key: { [string]: string }
): string
    local out = {}
    for _, key in ipairs(keys) do
        table.insert(
            out,
            tostring(key) .. "=" .. (values_by_key[tostring(key)] or "")
        )
    end
    return table.concat(out, "\n")
end

function H.nonempty(values: { [string]: string }): { [string]: string }?
    local out: { [string]: string } = {}
    local has_any = false
    for key, value in pairs(values) do
        if value ~= "" then
            out[key] = value
            has_any = true
        end
    end
    return has_any and out or nil
end

function H.build_import_request(
    form: NewServiceImportFormVm,
    dry_run: boolean
): Protocol.ServiceImportReq
    H.parse_key_value_lines(form.service_values_text, service_values)
    H.parse_key_value_lines(form.project_values_text, project_values)
    H.parse_key_value_lines(form.secret_values_text, secret_vals)

    local name = Helpers.trim(form.service_title)
    local provider = form.import_provider_id or ""
    local project_env: { [string]: Protocol.ProjectEnvChoice } = {}
    for key in pairs(choices) do
        project_env[key] = choices[key]
    end

    -- Mapas vazios ficam de fora: o daemon tem `serde(default)` e o `{}` Lua
    -- seria ambíguo (objeto ou array) no JSON.
    return {
        yaml = form.yaml_text or "",
        project_id = Stores.selection_project.selected_project_id or "",
        name = name ~= "" and name or nil,
        drop_domains = Helpers.is_true(form.drop_domains),
        git_provider_id = provider ~= "" and provider or nil,
        vars = H.nonempty(service_values),
        project_vars = H.nonempty(project_values),
        secrets = H.nonempty(secret_vals),
        project_env = next(project_env) ~= nil and project_env or nil,
        deploy = Helpers.is_true(form.deploy_after),
        dry_run = dry_run,
    }
end

function H.load_providers(api: Api.Client): ()
    local git_provider_list_ok, git_provider_list_response =
        api:rpc("GitProviderList")
    local provider_options = json.array {}
    if
        git_provider_list_ok
        and type(git_provider_list_response) == "table"
        and git_provider_list_response.GitProviders
    then
        local git_providers = git_provider_list_response.GitProviders
        for _, git_provider in ipairs(git_providers) do
            table.insert(
                provider_options,
                { id = git_provider.id, label = git_provider.name }
            )
        end
    end
    providers = provider_options
end

function H.render_providers(form: NewServiceImportFormVm): ()
    local rows = json.array {}
    for _, provider in ipairs(providers or {}) do
        table.insert(rows, {
            id = provider.id,
            label = provider.label,
            mark = (form.import_provider_id == provider.id) and "◉" or "○",
        })
    end
    form.import_providers = json.array(rows)
end

function H.show_report(
    form: NewServiceImportFormVm,
    report: Protocol.ServiceImportReport
): ()
    form.import_report = true
    form.import_conflict = report.name_conflict and true or false
    if Helpers.trim(form.service_title) == "" then
        form.service_title = report.service_name
    end

    local warns = json.array {}
    for _, warning in ipairs(report.warnings or {}) do
        table.insert(warns, { text = "• " .. tostring(warning.message) })
    end
    form.import_warnings = json.array(warns)
    form.import_has_warnings = #warns > 0 and true or false

    form.service_values_text =
        H.key_value_text(report.missing_service_vars or {}, service_values)
    form.project_values_text =
        H.key_value_text(report.missing_project_vars or {}, project_values)
    form.secret_values_text =
        H.key_value_text(report.missing_secrets or {}, secret_vals)
    form.import_has_service_missing = #(report.missing_service_vars or {}) > 0
            and true
        or false
    form.import_has_project_missing = #(report.missing_project_vars or {}) > 0
            and true
        or false
    form.import_has_secret_missing = #(report.missing_secrets or {}) > 0
            and true
        or false
    form.import_has_missing = (
        #(report.missing_service_vars or {})
            + #(report.missing_project_vars or {})
        > 0
    )
            and true
        or false

    form.import_missing_provider = report.missing_git_provider or ""

    status = report.project_env or {}
    local rows = json.array {}
    for _, status_entry in ipairs(status) do
        if not choices[status_entry.key] then
            choices[status_entry.key] = status_entry.choice
        end
        local info = (status_entry.is_secret and i18n.tr("secret · ") or "")
            .. i18n.tr(STATE_LABEL[status_entry.state] or status_entry.state)
        table.insert(rows, {
            key = status_entry.key,
            info = info,
            can_choose = status_entry.state ~= "Same" and true or false,
            choice = H.choice_label(status_entry, choices[status_entry.key]),
        })
    end
    form.import_project_env = json.array(rows)
    form.import_has_project_env = #rows > 0 and true or false
end

-- Pré-visualização (nada é gravado). Devolve se o relatório chegou.
function H.analyze_core(form: NewServiceImportFormVm): boolean
    local api = State.api
    if not api then
        return false
    end
    if Helpers.trim(form.yaml_text) == "" then
        form.import_error =
            i18n.tr("escolha um arquivo ou cole o texto do pacote")
        return false
    end

    form.import_error = ""
    form.import_message = i18n.tr("analisando…")
    form.import_busy = true
    local service_import_ok, service_import_response =
        api:rpc_checked { ServiceImport = H.build_import_request(form, true) }
    form.import_busy = false
    form.import_message = ""

    if
        not service_import_ok
        or type(service_import_response) ~= "table"
        or not service_import_response.ServiceImportReport
    then
        form.import_report = false
        form.import_error = "erro: " .. tostring(service_import_response)
        return false
    end

    local report = service_import_response.ServiceImportReport
    if report.missing_git_provider and providers == nil then
        H.load_providers(api)
    end
    H.show_report(form, report)
    H.render_providers(form)
    return true
end

function H.analyze(form: NewServiceImportFormVm): ()
    H.analyze_core(form)
end

-- "Escolher arquivo…": lê o .yml e já analisa.
function H.pick_file(form: NewServiceImportFormVm): ()
    local path = open_file {
        title = i18n.tr("Importar serviço (.yml)"),
        filters = { { name = "YAML", extensions = { "yml", "yaml" } } },
    }
    if not path then
        return
    end

    local read = fetch("file://" .. path)
    if not read.ok then
        form.import_error = i18n.tr("erro ao ler o arquivo: ")
            .. tostring(read.error)
        return
    end

    form.yaml_text = read.body
    form.import_file = path:match("([^/\\]+)$") or path
    form.service_title = ""
    H.analyze_core(form)
end

-- "Trocar pacote": volta ao início, sem lixo do pacote anterior.
function H.clear(form: NewServiceImportFormVm): ()
    choices = {}
    status = {}
    service_values = {}
    project_values = {}
    secret_vals = {}
    providers = nil
    form.yaml_text = ""
    form.import_file = ""
    form.service_title = ""
    form.import_report = false
    form.import_error = ""
    form.import_message = ""
    form.import_provider_id = ""
    form.drop_domains = false
    form.deploy_after = false
end

-- Passa para a próxima escolha da variável do projeto (ciclo). Sobrescrever
-- mexe no projeto e vale para os outros serviços dele: pede confirmação.
function H.choose(form: NewServiceImportFormVm, key: string): ()
    local matched_status: Protocol.ProjectEnvStatus? = nil
    for _, status_entry in ipairs(status) do
        if status_entry.key == key then
            matched_status = status_entry
        end
    end
    if not matched_status then
        return
    end

    local options: { Protocol.ProjectEnvChoice } =
        H.options_for(matched_status)
    local current_choice = choices[key] or matched_status.choice
    local current_index = 1
    for index, option in ipairs(options) do
        if option == current_choice then
            current_index = index
        end
    end

    local next_choice: Protocol.ProjectEnvChoice =
        options[(current_index % #options) + 1]
    if next_choice == "Overwrite" then
        local confirmed = confirm {
            title = i18n.tr("Sobrescrever no projeto?"),
            message = i18n.tr("Trocar ")
                .. key
                .. i18n.tr(
                    "no projeto altera o valor que os OUTROS serviços do "
                        .. "projeto também enxergam."
                ),
            confirm_label = i18n.tr("Sobrescrever"),
            destructive = true,
        }
        if not confirmed then
            next_choice = options[((current_index + 1) % #options) + 1]
        end
    end

    choices[key] = next_choice
    H.analyze_core(form)
end

function H.use_provider(form: NewServiceImportFormVm, provider_id: string): ()
    form.import_provider_id = (form.import_provider_id == provider_id) and ""
        or provider_id
    H.analyze_core(form)
end

-- Analisa de novo com o que foi digitado e só cria se estiver limpo.
function H.create(form: NewServiceImportFormVm): ()
    local api = State.api
    if not api then
        return
    end
    if not H.analyze_core(form) then
        return
    end
    if Helpers.is_true(form.import_conflict) then
        form.import_error = i18n.tr(
            "já existe um serviço com esse nome neste projeto — escolha outro"
        )
        return
    end
    if Helpers.is_true(form.import_has_missing) then
        form.import_error = i18n.tr("preencha os valores obrigatórios acima")
        return
    end

    form.import_error = ""
    form.import_message = i18n.tr("criando…")
    form.import_busy = true
    local service_import_ok, service_import_response =
        api:rpc_checked { ServiceImport = H.build_import_request(form, false) }
    form.import_busy = false
    form.import_message = ""

    if
        not service_import_ok
        or type(service_import_response) ~= "table"
        or not service_import_response.ServiceImportReport
    then
        form.import_error = "erro: " .. tostring(service_import_response)
        return
    end

    local report = service_import_response.ServiceImportReport
    broadcast("service_created", {
        project_id = Stores.selection_project.selected_project_id or "",
        name = report.service_name,
    })
    close_window()
end

-- O pacote que veio com a janela (Exportar para cá): analisa uma vez e
-- esquece, para "Trocar pacote" voltar ao arquivo.
function H.use_preset(form: NewServiceImportFormVm): ()
    local yaml = Stores.new_service_window.import_preset_yaml or ""
    if yaml == "" then
        return
    end
    local file = Stores.new_service_window.import_preset_file or ""
    Stores.new_service_window.set {
        import_preset_yaml = "",
        import_preset_file = "",
    }
    form.yaml_text = yaml
    form.import_file = file
    form.service_title = ""
    H.analyze_core(form)
end

return {
    -- O nome do projeto-alvo, no texto de cima.
    store = Stores.new_service_window,
    init = function(vm: NewServiceImportFormVm)
        H.use_preset(vm)
    end,
    state = {
        import_busy = false,
        import_conflict = false,
        import_error = "",
        import_file = "",
        import_has_missing = false,
        import_has_project_env = false,
        import_has_project_missing = false,
        import_has_secret_missing = false,
        import_has_service_missing = false,
        import_has_warnings = false,
        import_message = "",
        import_missing_provider = "",
        import_project_env = json.array({}) :: { ProjectEnvRow },
        import_provider_id = "",
        import_providers = json.array({}) :: { ProviderRow },
        import_report = false,
        import_warnings = json.array({}) :: { Warning },
        yaml_text = "",
        service_title = "",
        service_values_text = "",
        project_values_text = "",
        secret_values_text = "",
        drop_domains = false,
        deploy_after = false,
    },
    commands = {
        analyze = function(vm: NewServiceImportFormVm)
            H.analyze(vm)
        end,
        pick_file = function(vm: NewServiceImportFormVm)
            H.pick_file(vm)
        end,
        clear = function(vm: NewServiceImportFormVm)
            H.clear(vm)
        end,
        create = function(vm: NewServiceImportFormVm)
            H.create(vm)
        end,
        choose = function(vm: NewServiceImportFormVm, key: string)
            H.choose(vm, key)
        end,
        use_provider = function(
            vm: NewServiceImportFormVm,
            provider_id: string
        )
            H.use_provider(vm, provider_id)
        end,
    },
}
