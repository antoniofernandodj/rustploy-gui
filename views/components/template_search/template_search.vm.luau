--!strict
local H = {}

local State = require("../../scripts/infra/state")
local Stores = require("../../scripts/infra/screen_stores")

local typed_term = ""

-- Busca do catálogo de templates (filtra o cache no cliente).
function H.search_term(): string
    return typed_term
end

function H.search(search_text: string): ()
    typed_term = search_text or ""
    local term = string.lower(search_text or "")
    local rows = {}
    for _, template in ipairs(State.new_service_templates_all) do
        if
            term == ""
            or string.find(string.lower(template.name or ""), term, 1, true)
            or string.find(
                string.lower(template.description or ""),
                term,
                1,
                true
            )
        then
            table.insert(rows, template)
        end
    end
    Stores.new_service_window.set { new_service_templates = json.array(rows) }
end

return {
    state = { term = "" },
    init = function(vm: ComponentsTemplateSearchVm)
        vm.term = H.search_term()
    end,
    commands = {
        type_term = function(vm: ComponentsTemplateSearchVm, value: string)
            vm.term = value
            H.search(value)
        end,
    },
}
