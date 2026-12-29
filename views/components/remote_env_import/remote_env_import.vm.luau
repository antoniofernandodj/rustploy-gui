--!strict
-- remote_env_import.vm.luau — o assistente "Importar de outro servidor"
-- (docs/plano-importar-env-e-secrets-entre-servidores.md). Passos: `source`
-- (de onde e para onde), `choose` (o que trazer e se substitui) e `done` (o
-- resumo). As contas puras ficam em domain/remote_env_import; a conversa
-- com o daemon é RemoteEnvImportPlan e RemoteEnvImport.

local Protocol = require("../../scripts/types/protocol")
local State = require("../../scripts/infra/state")
local RemoteNetwork = require("../../scripts/domain/remote_network")
local Import = require("../../scripts/domain/remote_env_import")
local Stores = require("../../scripts/infra/screen_stores")

-- O que abriu o assistente (handlers/shell/explorer_remote.luau): a origem,
-- quando já se sabe (aberto nas Propriedades de um projeto ou serviço de
-- outro servidor), e o que a pessoa já marcou lá.
type Seed = {
    server_id: string?,
    project_id: string?,
    service_id: string?,
    variables: { string }?,
    secrets: { string }?,
}

local function read_seed(): Seed
    local raw = Stores.explorer.explorer_import_seed
    if raw == nil or raw == "" then
        return {}
    end
    local decoded = json.decode(raw)
    return if type(decoded) == "table" then decoded else {}
end

local function contains(list: { string }?, value: string): boolean
    for _, item in ipairs(list or {}) do
        if item == value then
            return true
        end
    end
    return false
end

type Option = { id: string, name: string }
type ResultLine = { line: string }

-- A opção "o projeto inteiro" das listas de serviço (o select não guarda "").
local WHOLE = "*"

local function whole_option(): Option
    return { id = WHOLE, name = i18n.tr("(o projeto inteiro)") }
end

local function service_or_nil(id: string): string?
    return if id == "" or id == WHOLE then nil else id
end

local function variables_of(
    vm: ComponentsRemoteEnvImportVm
): { Import.VariableRow }
    return (vm.variables :: unknown) :: { Import.VariableRow }
end

local function secrets_of(
    vm: ComponentsRemoteEnvImportVm
): { Import.SecretRow }
    return (vm.secrets :: unknown) :: { Import.SecretRow }
end

local function publish_rows(
    vm: ComponentsRemoteEnvImportVm,
    variables: { Import.VariableRow },
    secrets: { Import.SecretRow }
)
    vm.variables = json.array(variables)
    vm.secrets = json.array(secrets)
    vm.variables_empty = #variables == 0
    vm.secrets_empty = #secrets == 0
end

-- Projeto e serviços daqui, do snapshot (o hospedeiro da Infra já não vem).
local function local_projects(): { Option }
    local options: { Option } = {}
    for _, project in ipairs((State.snap and State.snap.projects) or {}) do
        table.insert(options, { id = project.id, name = project.name })
    end
    return options
end

local function local_services(project_id: string): { Option }
    local options: { Option } = { whole_option() }
    for _, entry in ipairs((State.snap and State.snap.services) or {}) do
        local record = entry.service
        if record.spec.project_id == project_id then
            table.insert(options, { id = record.id, name = record.spec.name })
        end
    end
    return options
end

-- "servidor › projeto › serviço", do que a pasta Rede já buscou.
local function source_label(
    server_id: string,
    project_id: string,
    service_id: string
): string
    local server = RemoteNetwork.server(server_id)
    local parts = { if server then server.name else server_id }
    local known = RemoteNetwork.contents()[server_id]
    for _, project in ipairs(if known then known.projects else {}) do
        if project.id == project_id then
            table.insert(parts, project.name)
            for _, record in ipairs(known.services[project.id] or {}) do
                if record.id == service_id then
                    table.insert(parts, record.spec.name)
                end
            end
        end
    end
    return table.concat(parts, " › ")
end

local function reset(vm: ComponentsRemoteEnvImportVm)
    vm.step = "source"
    vm.step_number = 1
    vm.problem = ""
    publish_rows(vm, {}, {})
    vm.result = json.array({})
    vm.replace = false
end

local function source(
    vm: ComponentsRemoteEnvImportVm
): Protocol.RemoteSecretLocation
    return Import.location(
        vm.server_id,
        vm.source_project_id,
        service_or_nil(vm.source_service_id)
    )
end

local function destination(
    vm: ComponentsRemoteEnvImportVm
): Protocol.RemoteSecretLocation
    return Import.location(
        nil,
        vm.destination_project_id,
        service_or_nil(vm.destination_service_id)
    )
end

-- A tela de onde o assistente foi aberto volta a ler o que mudou.
local function refresh_screens(vm: ComponentsRemoteEnvImportVm)
    local Stream = require("../../scripts/handlers/shell/stream")
    local service_id = service_or_nil(vm.destination_service_id)
    if service_id then
        local Services = require("../../scripts/handlers/services/services")
        Services.fetch_service_detail(service_id)
    end
    Stream.refresh_now()
    Stream.update_open_project()
end

local function start(vm: ComponentsRemoteEnvImportVm)
    reset(vm)
    local seed = read_seed()
    vm.pre_variables = json.array(seed.variables or {})
    vm.pre_secrets = json.array(seed.secrets or {})
    vm.destination_projects = json.array(local_projects())
    vm.destination_project_id = ""
    vm.destination_services = json.array({ whole_option() })
    vm.destination_service_id = WHOLE
    if seed.server_id and seed.server_id ~= "" then
        -- Aberto nas Propriedades de um projeto ou serviço de outro
        -- servidor: a origem é dele, só falta dizer para onde.
        vm.fixed_source = true
        vm.server_id = seed.server_id
        vm.source_project_id = seed.project_id or ""
        vm.source_service_id = seed.service_id or WHOLE
        vm.source_label = source_label(
            vm.server_id,
            vm.source_project_id,
            service_or_nil(vm.source_service_id) or ""
        )
        vm.step = "destination"
        vm.step_number = 2
        return
    end
    vm.fixed_source = false
    vm.server_id = ""
    vm.source_project_id = ""
    vm.source_service_id = WHOLE
end

return {
    init = function(vm: ComponentsRemoteEnvImportVm)
        start(vm)
    end,
    reset_on = { "session" },
    state = {
        step = "source",
        step_number = 1,
        fixed_source = false,
        pre_variables = json.array({}) :: { string },
        pre_secrets = json.array({}) :: { string },
        problem = "",
        server_id = "",
        source_project_id = "",
        source_service_id = WHOLE,
        destination_projects = json.array({}) :: { Option },
        destination_project_id = "",
        destination_services = json.array({}) :: { Option },
        destination_service_id = WHOLE,
        source_label = "",
        plan_title = "",
        variables = json.array({}) :: { Import.VariableRow },
        variables_empty = true,
        secrets = json.array({}) :: { Import.SecretRow },
        secrets_empty = true,
        replace = false,
        result = json.array({}) :: { ResultLine },
    },

    -- Com a origem dada, não há o que buscar.
    queries = {
        servers = {
            keys = { "session", "fixed_source" },
            run = function(
                vm: ComponentsRemoteEnvImportVm,
                signal: AbortController
            ): { Option }
                local options: { Option } = json.array({})
                if vm.fixed_source then
                    return options
                end
                local problem = RemoteNetwork.refresh_servers(signal)
                if problem then
                    error(problem, 0)
                end
                for _, server in ipairs(RemoteNetwork.servers()) do
                    table.insert(
                        options,
                        { id = server.id, name = server.name }
                    )
                end
                return options
            end,
        },
        projects = {
            keys = { "server_id", "fixed_source" },
            run = function(
                vm: ComponentsRemoteEnvImportVm,
                signal: AbortController
            ): { Option }
                local options: { Option } = json.array({})
                if vm.fixed_source or vm.server_id == "" then
                    return options
                end
                local response, problem =
                    RemoteNetwork.rpc(vm.server_id, "ProjectList", signal)
                if not response then
                    error(problem or "", 0)
                end
                -- O hospedeiro da Infra de lá não é projeto de ninguém (a
                -- árvore também o esconde).
                for _, project in ipairs(response.Projects or {}) do
                    if project.infra_host ~= true then
                        table.insert(
                            options,
                            { id = project.id, name = project.name }
                        )
                    end
                end
                return options
            end,
        },
        services = {
            keys = { "server_id", "source_project_id", "fixed_source" },
            run = function(
                vm: ComponentsRemoteEnvImportVm,
                signal: AbortController
            ): { Option }
                local options: { Option } = json.array({ whole_option() })
                local project_id = vm.source_project_id
                if
                    vm.fixed_source
                    or vm.server_id == ""
                    or project_id == ""
                then
                    return options
                end
                local response, problem = RemoteNetwork.rpc(
                    vm.server_id,
                    { ServiceList = { project_id = project_id } },
                    signal
                )
                if not response then
                    error(problem or "", 0)
                end
                for _, record in ipairs(response.Services or {}) do
                    table.insert(
                        options,
                        { id = record.id, name = record.spec.name }
                    )
                end
                return options
            end,
        },
    },

    computed = {
        no_servers = function(vm: ComponentsRemoteEnvImportVm)
            local servers = vm.servers
            return servers.status == "ready"
                and not servers.refreshing
                and #(servers.data or {}) == 0
        end,
        load_problem = function(vm: ComponentsRemoteEnvImportVm)
            for _, query in ipairs { vm.servers, vm.projects, vm.services } do
                if query.status == "error" then
                    return query.error
                end
            end
            return ""
        end,
    },

    commands = {
        open_wizard = function(vm: ComponentsRemoteEnvImportVm)
            start(vm)
            vm:reload("servers")
        end,
        retry_load = function(vm: ComponentsRemoteEnvImportVm)
            vm:reload("servers")
            vm:reload("projects")
            vm:reload("services")
        end,
        close_wizard = function(vm: ComponentsRemoteEnvImportVm)
            reset(vm)
            local remote =
                require("../../scripts/handlers/shell/explorer_remote")
            remote.close_import()
        end,
        -- Do passo "De onde" para o "Para onde".
        to_destination = function(vm: ComponentsRemoteEnvImportVm)
            if vm.server_id == "" or vm.source_project_id == "" then
                vm.problem =
                    i18n.tr("escolha o servidor e o projeto de origem")
                return
            end
            vm.source_label = source_label(
                vm.server_id,
                vm.source_project_id,
                service_or_nil(vm.source_service_id) or ""
            )
            vm.problem = ""
            vm.step = "destination"
            vm.step_number = 2
        end,
        pick_server = function(
            vm: ComponentsRemoteEnvImportVm,
            server_id: string
        )
            vm.server_id = server_id
            vm.source_project_id = ""
            vm.source_service_id = WHOLE
            vm.problem = ""
        end,
        pick_source_project = function(
            vm: ComponentsRemoteEnvImportVm,
            project_id: string
        )
            vm.source_project_id = project_id
            vm.source_service_id = WHOLE
        end,
        pick_destination_project = function(
            vm: ComponentsRemoteEnvImportVm,
            project_id: string
        )
            vm.destination_project_id = project_id
            vm.destination_services = json.array(local_services(project_id))
            vm.destination_service_id = WHOLE
        end,
        load_plan = function(vm: ComponentsRemoteEnvImportVm)
            if vm.server_id == "" or vm.source_project_id == "" then
                vm.problem =
                    i18n.tr("escolha o servidor e o projeto de origem")
                return
            end
            if vm.destination_project_id == "" then
                vm.problem = i18n.tr("escolha o projeto daqui")
                return
            end
            local response, problem = RemoteNetwork.call {
                RemoteEnvImportPlan = {
                    source = source(vm),
                    destination = destination(vm),
                },
            }
            local plan = response and response.RemoteEnvImportPlan
            if not plan then
                vm.problem = problem or i18n.tr("resposta inválida do daemon")
                return
            end
            local pre_variables = (vm.pre_variables :: unknown) :: { string }
            local pre_secrets = (vm.pre_secrets :: unknown) :: { string }
            local variables = Import.variable_rows(plan)
            local secrets = Import.secret_rows(plan)
            -- O que já estava marcado nas Propriedades de onde se veio.
            for _, row in ipairs(variables) do
                if contains(pre_variables, row.key) then
                    Import.toggle_variable(variables, secrets, row.key, true)
                end
            end
            for _, row in ipairs(secrets) do
                if contains(pre_secrets, row.name) then
                    Import.toggle_secret(secrets, row.name, true)
                end
            end
            publish_rows(vm, variables, secrets)
            vm.plan_title = string.format(
                i18n.tr("%d variável(is) e %d secret(s) na origem"),
                #(plan.variables or {}),
                #(plan.secrets or {})
            )
            vm.problem = ""
            vm.step = "choose"
            vm.step_number = 3
        end,
        toggle_variable = function(
            vm: ComponentsRemoteEnvImportVm,
            key: string,
            value: boolean | string
        )
            local variables, secrets = variables_of(vm), secrets_of(vm)
            Import.toggle_variable(
                variables,
                secrets,
                key,
                value == true or value == "true"
            )
            publish_rows(vm, variables, secrets)
        end,
        toggle_secret = function(
            vm: ComponentsRemoteEnvImportVm,
            name: string,
            value: boolean | string
        )
            local variables, secrets = variables_of(vm), secrets_of(vm)
            Import.toggle_secret(
                secrets,
                name,
                value == true or value == "true"
            )
            publish_rows(vm, variables, secrets)
        end,
        choose_all = function(vm: ComponentsRemoteEnvImportVm)
            local variables, secrets = variables_of(vm), secrets_of(vm)
            Import.toggle_all(variables, secrets, true)
            publish_rows(vm, variables, secrets)
        end,
        choose_none = function(vm: ComponentsRemoteEnvImportVm)
            local variables, secrets = variables_of(vm), secrets_of(vm)
            Import.toggle_all(variables, secrets, false)
            publish_rows(vm, variables, secrets)
        end,
        back = function(vm: ComponentsRemoteEnvImportVm)
            vm.problem = ""
            if vm.step == "destination" and not vm.fixed_source then
                vm.step = "source"
                vm.step_number = 1
            else
                vm.step = "destination"
                vm.step_number = 2
            end
        end,
        import = function(vm: ComponentsRemoteEnvImportVm)
            local variables, secrets = variables_of(vm), secrets_of(vm)
            local keys = Import.chosen_keys(variables)
            local names = Import.chosen_secrets(secrets)
            if #keys == 0 and #names == 0 then
                vm.problem =
                    i18n.tr("marque pelo menos uma variável ou secret")
                return
            end
            local replace = vm.replace == true
            if replace and Import.would_replace(variables, secrets) then
                local confirmed = confirm {
                    title = i18n.tr("Substituir o que já existe aqui?"),
                    message = i18n.tr(
                        "As variáveis e os secrets marcados que já existem "
                            .. "aqui ficam com o valor da origem. Quem os usa "
                            .. "só recebe o novo no próximo deploy."
                    ),
                    confirm_label = i18n.tr("Substituir"),
                    destructive = true,
                }
                if not confirmed then
                    return
                end
            end
            local response, problem = RemoteNetwork.call {
                RemoteEnvImport = {
                    source = source(vm),
                    destination = destination(vm),
                    variables = keys,
                    secrets = names,
                    on_exists = if replace then "Replace" else "Keep",
                },
            }
            local items = response and response.RemoteEnvImported
            if not items then
                vm.problem = problem or i18n.tr("resposta inválida do daemon")
                return
            end
            local lines, failed = Import.result_lines(items)
            local rows = {}
            for _, line in ipairs(lines) do
                table.insert(rows, { line = line })
            end
            vm.result = json.array(rows)
            vm.problem = ""
            vm.step = "done"
            vm.step_number = 4
            toast {
                message = if failed == 0
                    then i18n.tr("Importação concluída")
                    else string.format(
                        i18n.tr("Importação concluída, %d com falha"),
                        failed
                    ),
                kind = if failed == 0 then "success" else "warning",
            }
            refresh_screens(vm)
        end,
    },
}
