--!strict
--!nolint FunctionUnused
-- handlers/services/detail/links.luau — vínculos (dependências, consumidores, pré-deploy).
-- Parte de handlers/services/services.luau (a fachada); as funções ficam em `M`
-- (detail/hub.luau), a tabela única que os consumidores e os testes enxergam.

local Common = require("common")
local State = require("../../../infra/state")
local format = require("../../../presentation/format")
local LinkForm = require("../link_form")
local pre_deploy_checks_ids = Common.pre_deploy_checks_ids
local M = require("hub")

function M.refresh_links(spec: any, service_id: string): ()
    local pairs_list = State.last_pairs
    local project_env = {}
    for _, project in ipairs(State.snap and State.snap.projects or {}) do
        if project.id == spec.project_id then
            project_env = project.env_vars or {}
        end
    end
    local origins = format.typed_env_origins(spec, project_env)
    LinkForm.remember(spec, origins)
    ctx.service_links = format.link_rows(spec, pairs_list, origins)
    ctx.service_links_count = #(spec.links or {})
    ctx.service_link_options =
        format.link_options(spec, service_id, pairs_list)
    ctx.service_consumers =
        format.consumer_rows(service_id, spec.project_id, pairs_list)
    local consumers = json.decode(ctx.service_consumers) or {}
    ctx.service_consumers_count = #consumers
    ctx.service_consumer_options =
        format.consumer_options(spec, service_id, pairs_list)
    -- Formulário de vínculo novo a cada releitura (reset_on do painel).
    ctx.service_link_session = (tonumber(ctx.service_link_session) or 0) + 1
    ctx.service_is_shared_server = (spec.shared ~= nil) and true or false
    ctx.service_form_accept_links = (
        spec.shared ~= nil and spec.shared.accept_links ~= false
    )
            and true
        or false
end

-- Grava o spec de OUTRO serviço (o consumidor), do mesmo jeito que o
-- with_spec grava o deste: lê, muda, devolve. Recarrega a tela atual depois.
function M.with_other_spec(other_id: string, mutate: (spec: any) -> ()): ()
    local api = State.api
    if not api or other_id == "" then
        return
    end
    local get_ok, get_response = api:rpc { ServiceGet = { id = other_id } }
    if not get_ok or not get_response.Service then
        toast {
            message = tostring(i18n.tr("erro ao carregar o serviço")),
            kind = "error",
        }
        return
    end
    local spec = get_response.Service.spec
    mutate(spec)
    local update_ok, update_response =
        api:rpc_checked { ServiceUpdate = { id = other_id, spec = spec } }
    if update_ok then
        toast { message = tostring(i18n.tr("salvo")), kind = "success" }
        -- O snapshot só traz o spec novo no próximo tick: atualiza a cópia local
        -- para "quem usa este serviço" já aparecer certo.
        for _, pair in ipairs(State.last_pairs or {}) do
            if pair.svc and pair.svc.id == other_id then
                pair.svc.spec = spec
            end
        end
        M.fetch_service_detail(ctx.selected_service)
    else
        toast { message = tostring(update_response), kind = "error" }
    end
end

-- Move o `pre_deploy_job_id` legado pra `pre_deploy_job_ids` — mesmo idioma
-- de `materialize_domains`.
function M.materialize_pre_deploy(spec: any): ()
    if not spec.pre_deploy_job_ids or #spec.pre_deploy_job_ids == 0 then
        spec.pre_deploy_job_ids = json.array(pre_deploy_checks_ids(spec))
    end
    spec.pre_deploy_job_id = nil
end

return M
