--!strict
--!nolint FunctionUnused
-- handlers/services/detail/links.luau — vínculos (dependências, consumidores, pré-deploy).
-- Parte de handlers/services/services.luau (a fachada); as funções ficam em `M`
-- (detail/hub.luau), a tabela única que os consumidores e os testes enxergam.

local Common = require("common")
local State = require("../../../infra/state")
local Helpers = require("../../../support/helpers")
local format = require("../../../presentation/format")
local LinkForm = require("../link_form")
local pre_deploy_checks_ids = Common.pre_deploy_checks_ids
local with_spec = require("spec_mutation").with_spec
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
local function with_other_spec(other_id: string, mutate: (spec: any) -> ()): ()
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

-- "Este serviço usa ...": acrescenta (ou substitui) o vínculo montado pelo
-- formulário. O daemon valida (outro projeto só banco compartilhado, trava,
-- ciclo) e concede o acesso entre projetos.
function M.add_link(link: any): ()
    if not link then
        return
    end
    with_spec(function(spec: any): ()
        local kept = json.array {}
        for _, existing in ipairs(spec.links or {}) do
            table.insert(kept, existing)
        end
        -- Editar mantém a posição do vínculo; adicionar põe no fim.
        local position = nil
        for index, existing in ipairs(kept) do
            if existing.service_id == link.service_id then
                position = index
            end
        end
        if position then
            kept[position] = link
        else
            table.insert(kept, link)
        end
        spec.links = kept
    end)
end

function M.link_delete(target_id: string): ()
    if
        not confirm {
            title = i18n.tr("Desfazer o vínculo?"),
            message = i18n.tr(
                "Este serviço deixa de esperar o outro subir e, no próximo deploy, deixa de receber as variáveis de conexão dele. As variáveis que você digitou continuam."
            ),
            confirm_label = i18n.tr("Desfazer vínculo"),
            destructive = true,
        }
    then
        return
    end
    with_spec(function(spec: any): ()
        local kept = json.array {}
        for _, link in ipairs(spec.links or {}) do
            if link.service_id ~= target_id then
                table.insert(kept, link)
            end
        end
        spec.links = kept
    end)
end

-- "Quem usa este serviço": a mesma edição, feita do lado de quem é usado (grava
-- no serviço consumidor).
local function add_consumer(picked: string): ()
    local consumer_id = Helpers.trim(picked)
    local self_id = ctx.selected_service
    if consumer_id == "" or self_id == "" then
        return
    end
    with_other_spec(consumer_id, function(spec: any): ()
        local kept = json.array {}
        for _, link in ipairs(spec.links or {}) do
            if link.service_id ~= self_id then
                table.insert(kept, link)
            end
        end
        table.insert(kept, { service_id = self_id })
        spec.links = kept
    end)
end

function M.consumer_delete(consumer_id: string): ()
    local self_id = ctx.selected_service
    if
        not confirm {
            title = i18n.tr("Desfazer o vínculo?"),
            message = i18n.tr(
                "O outro serviço deixa de esperar este subir e, no próximo deploy, deixa de receber as variáveis de conexão dele. As variáveis que foram digitadas lá continuam."
            ),
            confirm_label = i18n.tr("Desfazer vínculo"),
            destructive = true,
        }
    then
        return
    end
    with_other_spec(consumer_id, function(spec: any): ()
        local kept = json.array {}
        for _, link in ipairs(spec.links or {}) do
            if link.service_id ~= self_id then
                table.insert(kept, link)
            end
        end
        spec.links = kept
    end)
end

-- A trava do banco compartilhado: aceita vínculos novos de outros projetos?
function M.accept_links(accept: boolean): ()
    with_spec(function(spec: any): ()
        if spec.shared ~= nil then
            spec.shared.accept_links = accept
        end
    end)
end

-- Adiciona o serviço escolhido às dependências. O daemon valida (sem ciclo, só
-- serviços do mesmo projeto) e a recusa aparece no toast de erro do with_spec.
local function add_dependency(picked: string): ()
    local dependency_id = Helpers.trim(picked)
    if dependency_id == "" then
        return
    end
    with_spec(function(spec: any): ()
        local kept = json.array {}
        local already = false
        for _, existing_id in ipairs(spec.depends_on or {}) do
            table.insert(kept, existing_id)
            if existing_id == dependency_id then
                already = true
            end
        end
        if not already then
            table.insert(kept, dependency_id)
        end
        spec.depends_on = kept
    end)
end

function M.dependency_delete(dependency_id: string): ()
    if
        not confirm {
            title = i18n.tr("Remover dependência?"),
            message = i18n.tr(
                "Este serviço deixa de esperar essa dependência subir antes dele."
            ),
            confirm_label = i18n.tr("Remover"),
            destructive = true,
        }
    then
        return
    end
    with_spec(function(spec: any): ()
        local kept = json.array {}
        for _, existing_id in ipairs(spec.depends_on or {}) do
            if existing_id ~= dependency_id then
                table.insert(kept, existing_id)
            end
        end
        spec.depends_on = kept
    end)
end

-- Move o `pre_deploy_job_id` legado pra `pre_deploy_job_ids` — mesmo idioma
-- de `materialize_domains`.
local function materialize_pre_deploy(spec: any): ()
    if not spec.pre_deploy_job_ids or #spec.pre_deploy_job_ids == 0 then
        spec.pre_deploy_job_ids = json.array(pre_deploy_checks_ids(spec))
    end
    spec.pre_deploy_job_id = nil
end

-- Adiciona o job escolhido ao
-- FIM da fila — a ordem de adição É a ordem de execução; reordene arrastando
-- na lista.
local function add_pre_deploy_check(picked: string): ()
    local job_id = Helpers.trim(picked)
    if job_id == "" then
        return
    end
    with_spec(function(spec: any): ()
        materialize_pre_deploy(spec)
        local already = false
        for _, queued_job_id in ipairs(spec.pre_deploy_job_ids) do
            if queued_job_id == job_id then
                already = true
                break
            end
        end
        if not already then
            table.insert(spec.pre_deploy_job_ids, job_id)
        end
    end)
end

function M.pre_deploy_check_delete(job_id: string): ()
    if
        not confirm {
            title = i18n.tr("Remover o check da fila?"),
            message = i18n.tr(
                "O job deixa de rodar antes de cada deploy deste serviço. O job em si não é apagado."
            ),
            confirm_label = i18n.tr("Remover"),
            destructive = true,
        }
    then
        return
    end
    with_spec(function(spec: any): ()
        materialize_pre_deploy(spec)
        local kept = json.array {}
        for _, queued_job_id in ipairs(spec.pre_deploy_job_ids) do
            if queued_job_id ~= job_id then
                table.insert(kept, queued_job_id)
            end
        end
        spec.pre_deploy_job_ids = kept
    end)
end

-- Reordena a fila (arraste): `v` é um JSON array de job_ids na nova ordem
-- (mesmo formato de `env_reorder` — o `reorder_key` do foreach é `id`).
function M.pre_deploy_check_reorder(reorder_json: string?): ()
    if not reorder_json then
        return
    end
    local json_decode_ok, job_ids = pcall(json.decode, reorder_json)
    if not json_decode_ok or type(job_ids) ~= "table" then
        return
    end
    with_spec(function(spec: any): ()
        materialize_pre_deploy(spec)
        spec.pre_deploy_job_ids = json.array(job_ids)
    end)
end

--- O botão "adicionar" de `service/pick_and_add.component.gv`.
function M.add_picked(kind: string, picked: string): ()
    if kind == "dependency" then
        add_dependency(picked)
    elseif kind == "consumer" then
        add_consumer(picked)
    elseif kind == "pre_deploy" then
        add_pre_deploy_check(picked)
    end
end

return M
