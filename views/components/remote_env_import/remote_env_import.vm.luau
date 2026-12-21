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

type Option = { id: string, name: string }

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

local function project_of_service(service_id: string): string
    for _, entry in ipairs((State.snap and State.snap.services) or {}) do
        if entry.service.id == service_id then
            return entry.service.spec.project_id
        end
    end
    return ""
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
    vm.problem = ""
    publish_rows(vm, {}, {})
    vm.result = json.array({})
    vm.replace = false
end

local function load_servers(vm: ComponentsRemoteEnvImportVm)
    local problem = RemoteNetwork.refresh_servers()
    local options: { Option } = {}
    for _, server in ipairs(RemoteNetwork.servers()) do
        table.insert(options, { id = server.id, name = server.name })
    end
    vm.servers = json.array(options)
    vm.no_servers = #options == 0
    vm.problem = problem or ""
end

local function load_remote_projects(
    vm: ComponentsRemoteEnvImportVm,
    server_id: string
)
    vm.projects = json.array({})
    vm.services = json.array({ whole_option() })
    vm.source_project_id = ""
    vm.source_service_id = WHOLE
    if server_id == "" then
        return
    end
    local response, problem = RemoteNetwork.rpc(server_id, "ProjectList")
    if not response then
        vm.problem = problem or ""
        return
    end
    local options: { Option } = {}
    -- O hospedeiro da Infra de lá não é projeto de ninguém (a árvore também
    -- o esconde).
    for _, project in ipairs(response.Projects or {}) do
        if project.infra_host ~= true then
            table.insert(options, { id = project.id, name = project.name })
        end
    end
    vm.projects = json.array(options)
    vm.problem = ""
end

local function load_remote_services(
    vm: ComponentsRemoteEnvImportVm,
    project_id: string
)
    vm.services = json.array({ whole_option() })
    vm.source_service_id = WHOLE
    if vm.server_id == "" or project_id == "" then
        return
    end
    local response, problem = RemoteNetwork.rpc(
        vm.server_id,
        { ServiceList = { project_id = project_id } }
    )
    if not response then
        vm.problem = problem or ""
        return
    end
    local options: { Option } = { whole_option() }
    for _, record in ipairs(response.Services or {}) do
        table.insert(options, { id = record.id, name = record.spec.name })
    end
    vm.services = json.array(options)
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

return {
    state = {
        open = false,
        step = "source",
        problem = "",
        servers = json.array({}),
        no_servers = false,
        server_id = "",
        projects = json.array({}),
        source_project_id = "",
        services = json.array({}),
        source_service_id = WHOLE,
        destination_projects = json.array({}),
        destination_project_id = "",
        destination_services = json.array({}),
        destination_service_id = WHOLE,
        source_label = "",
        plan_title = "",
        variables = json.array({}),
        variables_empty = true,
        secrets = json.array({}),
        secrets_empty = true,
        replace = false,
        result = json.array({}),
    },

    commands = {
        open_wizard = function(vm: ComponentsRemoteEnvImportVm)
            reset(vm)
            -- Aberto no painel de outro servidor: a origem é a dele, o destino
            -- fica em branco para a pessoa escolher.
            if vm.props.from_server_id ~= "" then
                vm.server_id = vm.props.from_server_id
                vm.source_project_id = vm.props.from_project_id
                vm.source_service_id = if vm.props.from_service_id ~= ""
                    then vm.props.from_service_id
                    else WHOLE
                vm.source_label = source_label(
                    vm.server_id,
                    vm.source_project_id,
                    vm.props.from_service_id
                )
                vm.destination_projects = json.array(local_projects())
                vm.destination_project_id = ""
                vm.destination_services = json.array({ whole_option() })
                vm.destination_service_id = WHOLE
                vm.no_servers = false
                vm.open = true
                return
            end
            local project_id = vm.props.project_id
            local service_id = vm.props.service_id
            if project_id == "" and service_id ~= "" then
                project_id = project_of_service(service_id)
            end
            vm.destination_projects = json.array(local_projects())
            vm.destination_project_id = project_id
            vm.destination_services = json.array(local_services(project_id))
            vm.destination_service_id = if service_id ~= ""
                then service_id
                else WHOLE
            load_servers(vm)
            vm.open = true
        end,
        close_wizard = function(vm: ComponentsRemoteEnvImportVm)
            vm.open = false
            reset(vm)
        end,
        pick_server = function(
            vm: ComponentsRemoteEnvImportVm,
            server_id: string
        )
            vm.server_id = server_id
            load_remote_projects(vm, server_id)
        end,
        pick_source_project = function(
            vm: ComponentsRemoteEnvImportVm,
            project_id: string
        )
            vm.source_project_id = project_id
            load_remote_services(vm, project_id)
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
            publish_rows(
                vm,
                Import.variable_rows(plan),
                Import.secret_rows(plan)
            )
            vm.plan_title = string.format(
                i18n.tr("%d variável(is) e %d secret(s) na origem"),
                #(plan.variables or {}),
                #(plan.secrets or {})
            )
            vm.problem = ""
            vm.step = "choose"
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
            vm.step = "source"
            vm.problem = ""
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
