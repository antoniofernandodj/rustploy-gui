--!strict
-- new_service.vm.luau — os botões da tela; a lógica está nos handlers.

local Screens = require("../scripts/infra/screen_stores")
local H = {}

local State = require("../scripts/infra/state")
local Helpers = require("../scripts/support/helpers")

-- "Cancelar": fecha a janela do wizard.
function H.new_service_cancel(): ()
    close_window()
end

-- "‹ Voltar": num passo interno volta à escolha de tipo; no passo inicial
-- (pick_type) fecha a janela.
function H.new_service_back(): ()
    local step = Screens.new_service.new_service_step
    if
        step == "pick_db"
        or step == "pick_broker"
        or step == "pick_storage"
        or step == "app_form"
        or step == "compose_form"
        or step == "pick_template"
        or step == "db_form"
        or step == "template_form"
        or step == "import_form"
    then
        Screens.new_service.new_service_step = "pick_type"
        Screens.new_service.new_service_message = ""
    else
        close_window()
    end
end

function H.new_service_kind(kind_choice: string): ()
    if kind_choice == "application" then
        Screens.new_service.new_service_step = "app_form"
    elseif kind_choice == "compose" then
        Screens.new_service.new_service_step = "compose_form"
    elseif kind_choice == "database" then
        Screens.new_service.new_service_step = "pick_db"
    elseif kind_choice == "broker" then
        Screens.new_service.new_service_step = "pick_broker"
    elseif kind_choice == "storage" then
        Screens.new_service.new_service_step = "pick_storage"
    elseif kind_choice == "template" then
        Screens.new_service.new_service_step = "pick_template"
    elseif kind_choice == "import" then
        Screens.new_service.new_service_step = "import_form"
    end
end

-- Banco escolhido: pré-preenche o formulário (senhas geradas no cliente).
function H.new_service_database(database_kind: string): ()
    local json_decode_ok, database_options = Helpers.decode_list(
        Screens.new_service_window.new_service_databases
    )
    if not json_decode_ok or type(database_options) ~= "table" then
        return
    end
    for _, database_option in ipairs(database_options) do
        if database_option.id == database_kind then
            State.session.new_service_database_kind = database_kind
            Screens.database_form.new_service_database_label = database_option.label
            Screens.database_form.new_service_image = database_option.image
            Screens.new_service.new_service_database_name = database_option.has_db_name
                    and "app"
                or ""
            Screens.new_service.new_service_database_user = database_option.user or ""
            Screens.database_form.new_service_database_has_dbname = database_option.has_db_name
                    and true
                or false
            Screens.database_form.new_service_database_has_user = database_option.has_user
                    and true
                or false
            Screens.database_form.new_service_database_has_password = true
            Screens.database_form.new_service_database_has_rootpw = database_option.has_rootpw
                    and true
                or false
            Screens.database_form.new_service_database_has_replica = database_option.has_replica
                    and true
                or false
            Screens.new_service.new_service_form_session = (tonumber(Screens.new_service.new_service_form_session) or 0) + 1
            Screens.new_service.new_service_step = "db_form"
            return
        end
    end
end

-- Storage escolhido (RustFS/MinIO): também compartilha o passo db_form. USER =
-- access key; PASSWORD = secret key. Os dois vazios = o daemon gera e guarda
-- como secret.
function H.new_service_storage(storage_kind: string): ()
    local json_decode_ok, storage_options =
        Helpers.decode_list(Screens.new_service_window.new_service_storages)
    if not json_decode_ok or type(storage_options) ~= "table" then
        return
    end
    for _, storage_option in ipairs(storage_options) do
        if storage_option.id == storage_kind then
            State.session.new_service_database_kind = storage_kind
            Screens.database_form.new_service_database_label = storage_option.label
            Screens.database_form.new_service_image = storage_option.image
            Screens.new_service.new_service_database_name = ""
            Screens.new_service.new_service_database_user = storage_option.user or ""
            Screens.database_form.new_service_database_has_dbname = false
            Screens.database_form.new_service_database_has_user = true
            Screens.database_form.new_service_database_has_password = true
            Screens.database_form.new_service_database_has_rootpw = false
            Screens.database_form.new_service_database_has_replica = false
            Screens.new_service.new_service_form_session = (tonumber(Screens.new_service.new_service_form_session) or 0) + 1
            Screens.new_service.new_service_step = "db_form"
            return
        end
    end
end

-- Broker escolhido: compartilha o passo db_form (mesmas chaves ns_db_*).
function H.new_service_broker(broker_kind: string): ()
    local json_decode_ok, broker_options =
        Helpers.decode_list(Screens.new_service_window.new_service_brokers)
    if not json_decode_ok or type(broker_options) ~= "table" then
        return
    end
    for _, broker_option in ipairs(broker_options) do
        if broker_option.id == broker_kind then
            State.session.new_service_database_kind = broker_kind
            Screens.database_form.new_service_database_label = broker_option.label
            Screens.database_form.new_service_image = broker_option.image
            Screens.new_service.new_service_database_name = ""
            Screens.new_service.new_service_database_user = broker_option.user or ""
            Screens.database_form.new_service_database_has_dbname = false
            Screens.database_form.new_service_database_has_user = broker_option.has_user and true
                or false
            Screens.database_form.new_service_database_has_password =
                Screens.database_form.new_service_database_has_user
            Screens.database_form.new_service_database_has_rootpw = false
            Screens.database_form.new_service_database_has_replica = false
            Screens.new_service.new_service_form_session = (tonumber(Screens.new_service.new_service_form_session) or 0) + 1
            Screens.new_service.new_service_step = "db_form"
            return
        end
    end
end

local template_session = 0

-- Template escolhido: carrega nome/slug + variáveis editáveis (do catálogo).
function H.new_service_pick_template(template_id: string): ()
    for _, template in ipairs(State.new_service_templates_all) do
        if template.id == template_id then
            State.session.new_service_template_id = template_id
            Screens.template_form.new_service_template_name = template.name
            State.session.new_service_name = template.slug or ""
            Screens.template_form.new_service_template_vars = template.vars or json.array({})

            Screens.template_form.new_service_template_values = "{}"
            template_session += 1
            Screens.new_service.new_service_template_session = template_session
            Screens.new_service.new_service_step = "template_form"
            return
        end
    end
end

return {
    store = { Screens.new_service, Screens.new_service_window },
    state = {},
    commands = {
        new_service_cancel = function(_vm)
            H.new_service_cancel()
        end,
        new_service_back = function(_vm)
            H.new_service_back()
        end,
        new_service_kind = function(_vm, arg: any)
            H.new_service_kind(arg)
        end,
        new_service_database = function(_vm, arg: any)
            H.new_service_database(arg)
        end,
        new_service_storage = function(_vm, arg: any)
            H.new_service_storage(arg)
        end,
        new_service_broker = function(_vm, arg: any)
            H.new_service_broker(arg)
        end,
        new_service_pick_template = function(_vm, arg: any)
            H.new_service_pick_template(arg)
        end,
    },
}
