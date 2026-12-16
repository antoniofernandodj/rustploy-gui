--!strict
--!nolint FunctionUnused
-- handlers/services/wizard.luau — wizard "Novo serviço". A construção do
-- ServiceSpec (incl. compose de banco/broker e blueprints de template) vive no
-- daemon: o cliente só coleta os campos e delega via Command::WizardCatalog
-- (catálogos) + WizardCreate (montagem+criação).

local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local Helpers = require("../../support/helpers")

local M = {}

-- A senha de banco/broker NÃO é gerada aqui: campo vazio = o daemon gera uma
-- forte ( /dev/urandom) e a guarda como secret. Antes era `math.random`
-- semeado por `os.time()`.

local function new_service_is_broker(kind_id: string): boolean
    return kind_id == "kafka" or kind_id == "rabbitmq" or kind_id == "nats"
end

local function new_service_is_storage(kind_id: string): boolean
    return kind_id == "rustfs" or kind_id == "minio"
end

-- O primeiro passo de cada começo. Com uma categoria da Infra (`database`,
-- `broker`, `storage`) o wizard só oferece o que a pasta guarda.
local FIRST_STEP: { [string]: string } = {
    import = "import_form",
    database = "pick_db",
    broker = "pick_broker",
    storage = "pick_storage",
}

function M.open_wizard(project_id: string, start: string, infra: boolean): ()
    local api = State.api
    if not api then
        return
    end
    local databases_json, brokers, storages, templates =
        json.array({}), json.array({}), json.array({}), json.array({})
    local wizard_catalog_ok, wizard_catalog_response =
        api:rpc { WizardCatalog = { search = "" } }
    if wizard_catalog_ok and wizard_catalog_response.WizardCatalog then
        databases_json = wizard_catalog_response.WizardCatalog.dbs
            or json.array({})
        brokers = wizard_catalog_response.WizardCatalog.brokers
            or json.array({})
        storages = wizard_catalog_response.WizardCatalog.storages
            or json.array({})
        templates = wizard_catalog_response.WizardCatalog.templates
            or json.array({})
    end
    local window = "store.new_service_window."
    local project_name = State.session.project_name
    open_window {
        component = "new_service",
        size = "560 700",
        decorations = false,
        resizable = false,
        data = {
            ["store.api.api_url"] = Stores.api.api_url or "",
            ["store.credential.api_token"] = Stores.credential.api_token or "",
            ["store.selection_project.selected_project_id"] = project_id,
            [window .. "new_service_project_name"] = project_name,
            ["store.new_service.new_service_step"] = FIRST_STEP[start]
                or "pick_type",
            [window .. "infra_category"] = if infra then start else "",
            [window .. "infra_mode"] = infra,
            [window .. "new_service_databases"] = databases_json,
            [window .. "new_service_brokers"] = brokers,
            [window .. "new_service_storages"] = storages,
            [window .. "new_service_templates"] = templates,
        } :: { [string]: unknown },
    }
end

--- Cria o serviço com o que o formulário do passo atual tem.
function M.create(form: { [string]: any }): ()
    local project_id = Stores.selection_project.selected_project_id or ""
    local api = State.api
    local infra = Helpers.is_true(Stores.new_service_window.infra_mode)
    if (project_id == "" and not infra) or not api then
        return
    end
    local step = Stores.new_service.new_service_step
    local kind, selected_template_id
    if step == "app_form" then
        kind, selected_template_id = "application", ""
    elseif step == "compose_form" then
        kind, selected_template_id = "compose", ""
    elseif step == "db_form" then
        selected_template_id = State.session.new_service_database_kind or ""
        kind = new_service_is_broker(selected_template_id) and "broker"
            or new_service_is_storage(selected_template_id) and "storage"
            or "database"
    elseif step == "template_form" then
        kind, selected_template_id =
            "template", State.session.new_service_template_id or ""
    else
        Stores.new_service.set {
            new_service_message = i18n.tr("passo inválido"),
        }
        return
    end

    -- Nome obrigatório, exceto no template (tem slug default).
    local name = Helpers.trim(form.name)
    local app_name = Helpers.trim(form.app_name)
    if step ~= "template_form" and app_name == "" and name == "" then
        Stores.app_form_shared.set {
            error_new_service_name = i18n.tr("informe um nome"),
        }
        return
    end
    Stores.app_form_shared.set { error_new_service_name = "" }

    -- Valores das variáveis do template, na ordem declarada.
    local tvals = json.array {}
    if step == "template_form" then
        local json_decode_ok, vars =
            Helpers.decode_list(Stores.template_form.new_service_template_vars)
        local typed_ok, typed = Helpers.decode_list(
            Stores.template_form.new_service_template_values
        )
        if json_decode_ok and type(vars) == "table" then
            for _, variable in ipairs(vars) do
                table.insert(
                    tvals,
                    typed_ok and typed[tostring(variable.idx)] or ""
                )
            end
        end
    end

    local create_request = {
        kind = kind,
        id = selected_template_id,
        project_id = project_id,
        name = name,
        app_name = app_name,
        db_name = Helpers.trim(form.db_name),
        user = Helpers.trim(form.user),
        password = Helpers.trim(form.password),
        root_password = Helpers.trim(form.root_password),
        image = Helpers.trim(Stores.database_form.new_service_image),
        use_replica = (Helpers.is_true(form.use_replica)),
        template_values = tvals,
        -- Porta externa automática + liberação no firewall (daemon aloca da
        -- faixa [external_ports]; sentinela host_port=0 no build_spec).
        expose_external = (Helpers.is_true(form.expose_external)),
    }
    Stores.new_service.set {
        new_service_message = i18n.tr("criando…"),
        new_service_busy = true,
    }
    local wizard_create_ok, wizard_create_response = api:rpc_checked(
        if infra
            then { InfraCreate = create_request } :: any
            else { WizardCreate = create_request }
    )
    if infra and wizard_create_ok and wizard_create_response.Service then
        local deploy_ok, deploy_response = api:rpc_checked {
            DeployStart = { service_id = wizard_create_response.Service.id },
        }
        if not deploy_ok then
            toast { message = tostring(deploy_response), kind = "error" }
        end
    end
    Stores.new_service.set { new_service_busy = false }
    if wizard_create_ok and wizard_create_response.Service then
        -- Sucesso: avisa a janela principal (que atualiza a grade de serviços
        -- do projeto aberto) e fecha esta janela do wizard.
        local display_name = (name ~= "" and name) or app_name
        broadcast("service_created", {
            project_id = project_id,
            name = display_name,
        })
        close_window()
    else
        Stores.new_service.set(
            "new_service_message",
            wizard_create_ok and i18n.tr("resposta inesperada")
                or ("erro: " .. wizard_create_response)
        )
        toast {
            message = tostring(
                wizard_create_ok and i18n.tr("resposta inesperada do daemon")
                    or wizard_create_response
            ),
            kind = "error",
        }
    end
end

return M
