--!strict
--!nolint FunctionUnused
-- new_service_window.luau — script da JANELA do wizard "Novo serviço", um
-- motor Glacier próprio e ISOLADO do app principal (aberto via open_window por
-- handlers/services/wizard.luau::open_new_service_window). Recebe a conexão
-- (store `api`/`credential`), o projeto-alvo e o catálogo (store
-- `new_service_window`) semeados por open_window({ data = ... }).
--
-- A lógica do wizard em si
-- (new_service_kind/new_service_database/new_service_create/…) vem de
-- handlers/services/wizard.luau, carregado abaixo por require (define as
-- funções globais que o template usa). require resolve relativo a ESTE arquivo
-- (scripts/): "state", "infra/net/api" e "handlers/services/wizard" — os
-- mesmos módulos do app principal, mas neste motor isolado (State.api é
-- reconstruído da conexão semeada).
--
-- O catálogo (new_service_databases/new_service_brokers/new_service_templates,
-- no store `new_service_window`) vem SEMEADO via open_window({data}) — a
-- janela principal já o buscou. NÃO buscamos aqui no init: o `fetch` de um
-- init é descartado pelo motor (só ações despachadas rodam no executor); por
-- isso o antigo `load_catalog()` no init deixava as listas vazias.

local Stores = require("infra/screen_stores")
local Helpers = require("support/helpers")
local State = require("infra/state")
local Api = require("infra/net/api")

function init(): ()
    -- Reconstrói o cliente da API a partir da conexão semeada (usado pelo
    -- new_service_create, que é uma ação despachada — aí o fetch funciona).
    local url = Stores.api.api_url or ""
    if url ~= "" then
        State.api = Api.new(url, Stores.credential.api_token)
    end

    -- Decodifica os templates semeados para State (usado por
    -- new_service_pick_template/ a busca, que leem
    -- State.new_service_templates_all, não o contexto).
    local json_decode_ok, all =
        Helpers.decode_list(Stores.new_service_window.new_service_templates)
    State.new_service_templates_all = (json_decode_ok and type(all) == "table")
            and all
        or {}

    -- Estado inicial do wizard (o catálogo já veio no contexto via data).
    State.session.new_service_name = ""
    Stores.new_service.set {
        new_service_message = "",
        new_service_busy = false,
    }
    Stores.app_form_shared.set { error_new_service_name = "" }
    -- As listas que o markup percorre com `each` leem a chave crua: grava-as
    -- (sem semente do pai, valem os padrões do store).
    local window = Stores.new_service_window
    window.set("new_service_templates", window.new_service_templates)
    window.set("new_service_databases", window.new_service_databases)
    window.set("new_service_brokers", window.new_service_brokers)
    window.set("new_service_storages", window.new_service_storages)
    Stores.new_service.set {
        new_service_step = (window.new_service_start == "import")
                and "import_form"
            or "pick_type",
    }

    -- O passo "Importar" (import_form.vm.luau) guarda o próprio estado: nasce
    -- zerado com o ViewModel.
end
