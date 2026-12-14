--!strict
local Protocol = require("../../scripts/types/protocol")
local Stores = require("../../scripts/infra/screen_stores")
local H = {}

local Mod = require("../../scripts/handlers/services/services")
local Common = require("../../scripts/handlers/services/detail/common")
local Helpers = require("../../scripts/support/helpers")
local Revision = require("../../scripts/infra/revision")

-- Título editável do serviço (service.component.gv): cada tecla reinicia
-- `title_save_timer` (debounce de 0,5 s antes de gravar) e `title_toast_timer`
-- (o toast "Nome salvo" só sai depois de 2 s sem nenhuma gravação). Enquanto
-- `title_save_timer` existe há texto digitado ainda não gravado:
-- `fetch_service_detail` não pode sobrescrever o campo com o nome antigo do
-- servidor.
local TITLE_SAVE_DELAY_MS = 500

local TITLE_TOAST_IDLE_MS = 2000

-- on_change do título do cabeçalho (input disfarçado de título). Não há botão:
-- grava 0,5 s depois da última tecla, e só avisa (toast) quando passam 2 s sem
-- nova gravação, para digitar não virar uma chuva de "Salvo".
function H.service_title_change(value: string): ()
    local typed_title = value
    if Common.title_timers.save then
        Common.title_timers.save:cancel()
    end
    local service_id = Stores.selection_service.selected_service
    Common.title_timers.save = after(TITLE_SAVE_DELAY_MS, function(): ()
        Common.title_timers.save = nil
        local name = Helpers.trim(typed_title)
        -- Saiu do serviço no meio do debounce, campo vazio ou nada mudou:
        -- nada a gravar (vazio nunca é gravado; o campo volta ao nome real
        -- no próximo fetch).
        if
            Stores.selection_service.selected_service ~= service_id
            or name == ""
            or name == Stores.service.service_name
        then
            if name == "" then
                Revision.bump()
            end
            return
        end
        Mod.with_spec(function(spec: Protocol.ServiceSpec): ()
            spec.name = name
        end, true)
        if Common.title_timers.toast then
            Common.title_timers.toast:cancel()
        end
        Common.title_timers.toast = after(TITLE_TOAST_IDLE_MS, function(): ()
            Common.title_timers.toast = nil
            toast { message = i18n.tr("Nome salvo"), kind = "success" }
        end)
    end)
end

function H.title_change(value: string): ()
    H.service_title_change(value)
end

return {
    state = { typed = "" },
    reset_on = { "owner", "server", "revision" },
    init = function(vm: ComponentsServiceTitleVm)
        vm.typed = vm.props.server
    end,
    commands = {
        change = function(vm: ComponentsServiceTitleVm, value: string)
            vm.typed = value
            H.title_change(value)
        end,
    },
}
