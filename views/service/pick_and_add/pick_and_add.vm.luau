--!strict
local Screens = require("../../scripts/infra/screen_stores")
local H = {}

local Mod = require("../../scripts/handlers/services/services")
local Helpers = require("../../scripts/support/helpers")

-- "Quem usa este serviço": a mesma edição, feita do lado de quem é usado (grava
-- no serviço consumidor).
function H.add_consumer(picked: string): ()
    local consumer_id = Helpers.trim(picked)
    local self_id = Screens.selection_service.selected_service
    if consumer_id == "" or self_id == "" then
        return
    end
    Mod.with_other_spec(consumer_id, function(spec: any): ()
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

-- Adiciona o serviço escolhido às dependências. O daemon valida (sem ciclo, só
-- serviços do mesmo projeto) e a recusa aparece no toast de erro do with_spec.
function H.add_dependency(picked: string): ()
    local dependency_id = Helpers.trim(picked)
    if dependency_id == "" then
        return
    end
    Mod.with_spec(function(spec: any): ()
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

-- Adiciona o job escolhido ao
-- FIM da fila — a ordem de adição É a ordem de execução; reordene arrastando
-- na lista.
function H.add_pre_deploy_check(picked: string): ()
    local job_id = Helpers.trim(picked)
    if job_id == "" then
        return
    end
    Mod.with_spec(function(spec: any): ()
        Mod.materialize_pre_deploy(spec)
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

--- O botão "adicionar" de `service/pick_and_add.component.gv`.
function H.add_picked(kind: string, picked: string): ()
    if kind == "dependency" then
        H.add_dependency(picked)
    elseif kind == "consumer" then
        H.add_consumer(picked)
    elseif kind == "pre_deploy" then
        H.add_pre_deploy_check(picked)
    end
end

return {
    -- `options` é `state` porque o select não enxerga lista ligada a uma prop: o `init`
    -- a copia de `choices`, e roda de novo quando `choices` muda.
    state = { picked = "", options = "[]" },
    -- a contagem muda quando o item entra: o campo volta ao vazio
    reset_on = { "service_id", "count", "choices" },
    init = function(vm)
        vm.options = vm.props.choices or "[]"
    end,
    -- um comando por caso: prop literal (`kind = consumer`) não chega em vm.props
    commands = {
        submit_dependency = function(vm)
            H.add_picked(
                "dependency",
                vm.picked
            )
        end,
        submit_consumer = function(vm)
            H.add_picked(
                "consumer",
                vm.picked
            )
        end,
        submit_pre_deploy = function(vm)
            H.add_picked(
                "pre_deploy",
                vm.picked
            )
        end,
    },
}
