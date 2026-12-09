--!strict
-- advanced.vm.luau — os botões da tela; a lógica está nos handlers.

local H = {}

local Mod = require("../../scripts/handlers/services/services")

function H.consumer_delete(consumer_id: string): ()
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
    Mod.with_other_spec(consumer_id, function(spec: any): ()
        local kept = json.array {}
        for _, link in ipairs(spec.links or {}) do
            if link.service_id ~= self_id then
                table.insert(kept, link)
            end
        end
        spec.links = kept
    end)
end

function H.dependency_delete(dependency_id: string): ()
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
    Mod.with_spec(function(spec: any): ()
        local kept = json.array {}
        for _, existing_id in ipairs(spec.depends_on or {}) do
            if existing_id ~= dependency_id then
                table.insert(kept, existing_id)
            end
        end
        spec.depends_on = kept
    end)
end

return {
    state = {},
    commands = {
        consumer_delete = function(_vm, arg: any)
            H.consumer_delete(arg)
        end,
        dependency_delete = function(_vm, arg: any)
            H.dependency_delete(arg)
        end,
    },
}
