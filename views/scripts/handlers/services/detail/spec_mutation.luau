--!strict
--!nolint FunctionUnused
-- handlers/services/detail/spec_mutation.luau — ServiceGet → muta →
-- ServiceUpdate. Parte de handlers/services/services.luau (a fachada); as
-- funções ficam em `M` (detail/hub.luau), a tabela única que os consumidores e
-- os testes enxergam.

local Stores = require("../../../infra/screen_stores")
local State = require("../../../infra/state")
local ServiceSpec = require("../../../domain/service_spec")
local M = require("hub")

-- `ServiceSpec.update` com o retorno na tela: a mensagem da aba, o toast e o
-- fetch do detalhe.
function M.with_spec(mutate: (spec: any) -> (), quiet: boolean?): boolean
    local service_id = Stores.selection_service.selected_service
    local api = State.api
    if not api or service_id == "" then
        return false
    end
    local ok, message, load_failed =
        ServiceSpec.update(api, service_id, mutate)
    if load_failed then
        Stores.advanced_shared_2.set {
            service_action_message = i18n.tr("erro ao carregar spec"),
        }
        toast {
            message = tostring(i18n.tr("erro ao carregar o serviço")),
            kind = "error",
        }
    elseif ok then
        Stores.advanced_shared_2.set {
            service_action_message = i18n.tr("salvo"),
        }
        if not quiet then
            toast { message = tostring("Salvo"), kind = "success" }
        end
        M.fetch_service_detail(service_id)
    else
        Stores.advanced_shared_2.set {
            service_action_message = i18n.tr("erro: ") .. (message or ""),
        }
        toast { message = tostring(message), kind = "error" }
    end
    return ok
end

-- O mesmo, para os comandos de ViewModel (service/domains.vm.luau).
M.save_spec = M.with_spec

return { with_spec = M.with_spec }
