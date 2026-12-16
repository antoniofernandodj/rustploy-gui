--!strict
-- new_service.vm.luau — os botões da tela; a lógica está nos handlers.

local Stores = require("../scripts/infra/screen_stores")
local NewService = Stores.new_service
local DatabaseForm = Stores.database_form
local H = {}

local State = require("../scripts/infra/state")
local Helpers = require("../scripts/support/helpers")
local Api = require("../scripts/infra/net/api")

-- "Cancelar": fecha a janela do wizard.
function H.new_service_cancel(): ()
    close_window()
end

-- "‹ Voltar": num passo interno volta à escolha de tipo; no passo inicial
-- (pick_type) fecha a janela.
function H.new_service_back(): ()
    local step = NewService.new_service_step
    local category = Stores.new_service_window.infra_category or ""
    if category ~= "" then
        -- Aberto por uma categoria da Infra: não há escolha de tipo.
        if step == "db_form" then
            NewService.set { new_service_message = "" }
            H.new_service_kind(category)
        else
            close_window()
        end
        return
    end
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
        NewService.set {
            new_service_step = "pick_type",
            new_service_message = "",
        }
    else
        close_window()
    end
end

function H.new_service_kind(kind_choice: string): ()
    if kind_choice == "application" then
        NewService.set { new_service_step = "app_form" }
    elseif kind_choice == "compose" then
        NewService.set { new_service_step = "compose_form" }
    elseif kind_choice == "database" then
        NewService.set { new_service_step = "pick_db" }
    elseif kind_choice == "broker" then
        NewService.set { new_service_step = "pick_broker" }
    elseif kind_choice == "storage" then
        NewService.set { new_service_step = "pick_storage" }
    elseif kind_choice == "template" then
        NewService.set { new_service_step = "pick_template" }
    elseif kind_choice == "import" then
        NewService.set { new_service_step = "import_form" }
    end
end

-- Banco escolhido: pré-preenche o formulário (senhas geradas no cliente).
function H.new_service_database(database_kind: string): ()
    local json_decode_ok, database_options =
        Helpers.decode_list(Stores.new_service_window.new_service_databases)
    if not json_decode_ok or type(database_options) ~= "table" then
        return
    end
    for _, option in ipairs(database_options) do
        if option.id == database_kind then
            State.session.new_service_database_kind = database_kind
            DatabaseForm.set("new_service_database_label", option.label)
            DatabaseForm.set("new_service_image", option.image)
            NewService.set {
                new_service_database_name = option.has_db_name and "app" or "",
                new_service_database_user = option.user or "",
            }
            DatabaseForm.set {
                new_service_database_has_dbname = option.has_db_name and true
                    or false,
                new_service_database_has_user = option.has_user and true
                    or false,
                new_service_database_has_password = true,
                new_service_database_has_rootpw = option.has_rootpw and true
                    or false,
                new_service_database_has_replica = option.has_replica and true
                    or false,
            }
            NewService.set(
                "new_service_form_session",
                (tonumber(NewService.new_service_form_session) or 0) + 1
            )
            NewService.set { new_service_step = "db_form" }
            return
        end
    end
end

-- Storage escolhido (RustFS/MinIO): também compartilha o passo db_form. USER =
-- access key; PASSWORD = secret key. Os dois vazios = o daemon gera e guarda
-- como secret.
function H.new_service_storage(storage_kind: string): ()
    local json_decode_ok, storage_options =
        Helpers.decode_list(Stores.new_service_window.new_service_storages)
    if not json_decode_ok or type(storage_options) ~= "table" then
        return
    end
    for _, storage_option in ipairs(storage_options) do
        if storage_option.id == storage_kind then
            State.session.new_service_database_kind = storage_kind
            DatabaseForm.set(
                "new_service_database_label",
                storage_option.label
            )
            DatabaseForm.set("new_service_image", storage_option.image)
            NewService.set {
                new_service_database_name = "",
                new_service_database_user = storage_option.user or "",
            }
            DatabaseForm.set {
                new_service_database_has_dbname = false,
                new_service_database_has_user = true,
                new_service_database_has_password = true,
                new_service_database_has_rootpw = false,
                new_service_database_has_replica = false,
            }
            NewService.set(
                "new_service_form_session",
                (tonumber(NewService.new_service_form_session) or 0) + 1
            )
            NewService.set { new_service_step = "db_form" }
            return
        end
    end
end

-- Broker escolhido: compartilha o passo db_form (mesmas chaves ns_db_*).
function H.new_service_broker(broker_kind: string): ()
    local json_decode_ok, broker_options =
        Helpers.decode_list(Stores.new_service_window.new_service_brokers)
    if not json_decode_ok or type(broker_options) ~= "table" then
        return
    end
    for _, option in ipairs(broker_options) do
        if option.id == broker_kind then
            State.session.new_service_database_kind = broker_kind
            DatabaseForm.set("new_service_database_label", option.label)
            DatabaseForm.set("new_service_image", option.image)
            NewService.set {
                new_service_database_name = "",
                new_service_database_user = option.user or "",
            }
            DatabaseForm.set {
                new_service_database_has_dbname = false,
                new_service_database_has_user = option.has_user and true
                    or false,
            }
            DatabaseForm.set(
                "new_service_database_has_password",
                DatabaseForm.new_service_database_has_user
            )
            DatabaseForm.set {
                new_service_database_has_rootpw = false,
                new_service_database_has_replica = false,
            }
            NewService.set(
                "new_service_form_session",
                (tonumber(NewService.new_service_form_session) or 0) + 1
            )
            NewService.set { new_service_step = "db_form" }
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
            Stores.template_form.set(
                "new_service_template_name",
                template.name
            )
            State.session.new_service_name = template.slug or ""
            Stores.template_form.set {
                new_service_template_vars = template.vars or json.array({}),
            }

            Stores.template_form.set { new_service_template_values = "{}" }
            template_session += 1
            NewService.set("new_service_template_session", template_session)
            NewService.set { new_service_step = "template_form" }
            return
        end
    end
end

-- A janela abre com a conexão (store `api`/`credential`), o projeto-alvo e o
-- catálogo (store `new_service_window`) semeados por open_window({ data }):
-- a janela principal já buscou o catálogo, porque um `fetch` no init não
-- chega ao executor.
local function start(): ()
    -- O cliente da API (usado por new_service_create, uma ação despachada).
    local url = Stores.api.api_url or ""
    if url ~= "" then
        State.api = Api.new(url, Stores.credential.api_token)
    end

    -- Os templates semeados, decodificados: a escolha de um template e a busca
    -- leem State.new_service_templates_all.
    local catalog = Stores.new_service_window
    local ok, all = Helpers.decode_list(catalog.new_service_templates)
    State.new_service_templates_all = if ok and type(all) == "table"
        then all
        else {}

    State.session.new_service_name = ""
    NewService.set {
        new_service_message = "",
        new_service_busy = false,
    }
    Stores.app_form_shared.set { error_new_service_name = "" }
    -- As listas que o markup percorre com `each` leem a chave crua: grava-as
    -- (sem semente do pai, valem os padrões do store).
    catalog.set("new_service_templates", catalog.new_service_templates)
    catalog.set("new_service_databases", catalog.new_service_databases)
    catalog.set("new_service_brokers", catalog.new_service_brokers)
    catalog.set("new_service_storages", catalog.new_service_storages)
    -- O passo "Importar" (import_form.vm.luau) guarda o próprio estado: nasce
    -- zerado com o ViewModel dele.
end

return {
    store = Stores.of(Stores.new_service, Stores.new_service_window),
    state = {},
    init = function(_vm: NewServiceVm)
        start()
    end,
    commands = {
        new_service_cancel = function(_vm: NewServiceVm)
            H.new_service_cancel()
        end,
        new_service_back = function(_vm: NewServiceVm)
            H.new_service_back()
        end,
        new_service_kind = function(_vm: NewServiceVm, arg: string)
            H.new_service_kind(arg)
        end,
        new_service_database = function(_vm: NewServiceVm, arg: string)
            H.new_service_database(arg)
        end,
        new_service_storage = function(_vm: NewServiceVm, arg: string)
            H.new_service_storage(arg)
        end,
        new_service_broker = function(_vm: NewServiceVm, arg: string)
            H.new_service_broker(arg)
        end,
        new_service_pick_template = function(_vm: NewServiceVm, arg: string)
            H.new_service_pick_template(arg)
        end,
    },
}
