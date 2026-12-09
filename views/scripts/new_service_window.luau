--!strict
--!nolint FunctionUnused
-- new_service_window.luau — script da JANELA do wizard "Novo serviço", um
-- motor Glacier próprio e ISOLADO do app principal (aberto via open_window por
-- handlers/services/wizard.luau::open_new_service_window). Recebe a conexão
-- (api_url/api_token) e o projeto-alvo (selected_project_id/project_name)
-- semeados no contexto por open_window({ data = ... }).
--
-- A lógica do wizard em si
-- (new_service_kind/new_service_database/new_service_create/…) vem de
-- handlers/services/wizard.luau, carregado abaixo por require (define as funções
-- globais que o template usa). require resolve relativo a ESTE arquivo
-- (scripts/): "state", "infra/net/api" e "handlers/services/wizard" — os mesmos módulos do
-- app principal, mas neste motor isolado (State.api é reconstruído da conexão
-- semeada).
--
-- O catálogo (new_service_databases/new_service_brokers/new_service_templates)
-- vem SEMEADO via open_window({data}) — a janela principal já o buscou. NÃO
-- buscamos aqui no init: o `fetch` de um init é descartado pelo motor (só
-- ações despachadas rodam no executor); por isso o antigo `load_catalog()` no
-- init deixava as listas vazias.

local Helpers = require("support/helpers")
local State = require("infra/state")
local Api = require("infra/net/api")
require("handlers/services/wizard")
require("handlers/services/bundle_import")

function init(): ()
    -- Reconstrói o cliente da API a partir da conexão semeada (usado pelo
    -- new_service_create, que é uma ação despachada — aí o fetch funciona).
    local url = ctx.api_url or ""
    if url ~= "" then
        State.api = Api.new(url, ctx.api_token)
    end

    -- Decodifica os templates semeados para State (usado por
    -- new_service_pick_template/ a busca, que leem
    -- State.new_service_templates_all, não o contexto).
    local json_decode_ok, all = Helpers.decode_list(ctx.new_service_templates)
    State.new_service_templates_all = (json_decode_ok and type(all) == "table")
            and all
        or {}

    -- Estado inicial do wizard (o catálogo já veio no contexto via data).
    ctx.new_service_name = ""
    ctx.new_service_message = ""
    ctx.new_service_busy = false
    ctx.error_new_service_name = ""
    ctx.infra_mode = ctx.infra_mode == true
    ctx.new_service_step = (ctx.new_service_start == "import")
            and "import_form"
        or "pick_type"

    -- Passo "Importar" (handlers/services/bundle_import.luau).
    ctx.import_file = ""
    ctx.import_report = false
    ctx.import_error = ""
    ctx.import_message = ""
    ctx.import_busy = false
    ctx.import_provider_id = ""
end
