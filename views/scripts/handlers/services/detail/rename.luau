--!strict
--!nolint FunctionUnused
-- handlers/services/detail/rename.luau — renomear o serviço (aba General).
-- Parte de handlers/services/services.luau (a fachada); as funções ficam em `M`
-- (detail/hub.luau), a tabela única que os consumidores e os testes enxergam.

local Common = require("common")
local State = require("../../../infra/state")
local Helpers = require("../../../support/helpers")
local format = require("../../../presentation/format")
local Revision = require("../../../support/revision")
local with_spec = require("spec_mutation").with_spec
local M = require("hub")

-- Título editável do serviço (service.component.gv): cada tecla reinicia
-- `title_save_timer` (debounce de 0,5 s antes de gravar) e `title_toast_timer`
-- (o toast "Nome salvo" só sai depois de 2 s sem nenhuma gravação). Enquanto
-- `title_save_timer` existe há texto digitado ainda não gravado:
-- `fetch_service_detail` não pode sobrescrever o campo com o nome antigo do
-- servidor.
local TITLE_SAVE_DELAY_MS = 500

local TITLE_TOAST_IDLE_MS = 2000

-- on_validation_error do form(name = service_rename): o motor já acendeu o
-- :invalid e publicou {error_edit_service_name}; aqui é só o aviso.
function M.service_rename_show_validation_errors(_erros_json: string?): ()
    toast { message = i18n.tr("Informe o nome do serviço"), kind = "warning" }
end

-- on_change do título do cabeçalho (input disfarçado de título). Não há botão:
-- grava 0,5 s depois da última tecla, e só avisa (toast) quando passam 2 s sem
-- nova gravação, para digitar não virar uma chuva de "Salvo".
function M.service_title_change(value: string): ()
    local typed_title = value
    if Common.title_timers.save then
        Common.title_timers.save:cancel()
    end
    local service_id = ctx.selected_service
    Common.title_timers.save = after(TITLE_SAVE_DELAY_MS, function(): ()
        Common.title_timers.save = nil
        local name = Helpers.trim(typed_title)
        -- Saiu do serviço no meio do debounce, campo vazio ou nada mudou:
        -- nada a gravar (vazio nunca é gravado; o campo volta ao nome real
        -- no próximo fetch).
        if
            ctx.selected_service ~= service_id
            or name == ""
            or name == ctx.service_name
        then
            if name == "" then
                Revision.bump()
            end
            return
        end
        with_spec(function(spec: any): ()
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

function M.title_change(value: string): ()
    M.service_title_change(value)
end

-- (legado: o botão "Renomear" da aba General foi substituído pelo título
-- editável acima; mantido por referência.)
-- on_submit: só roda com a validação (rules="required") aprovada. Unicidade
-- dentro do projeto é checada no daemon (a mensagem volta no toast).
function M.save_service_name(): ()
    local name = Helpers.trim(ctx.edit_service_name)
    if name == "" or name == ctx.service_name then
        return
    end
    with_spec(function(spec)
        spec.name = name
    end)
end

-- TODO(portas-tcp): substituídos pela lista de portas
-- (tcp_port_add/tcp_port_delete), 2026-11. Mantidos comentados: editavam o
-- `host_port` único, que agora é só espelho. function domain_hostport_save():
-- ()
--     with_spec(function(spec: any): ()
--         spec.host_port = tonumber(Helpers.trim(ctx.service_form_host_port))
--     end)
-- end
--
-- function domain_hostport_auto(): ()
--     with_spec(function(spec: any): ()
--         spec.host_port = 0
--     end)
-- end

-- Sugestões de porta do container, para a aba Domains.
function M.suggest_ports(): ()
    local api = State.api
    local service_id = ctx.selected_service
    if not api or not service_id or service_id == "" then
        return
    end
    local ok, response = api:rpc_checked {
        ServicePortSuggestions = { service_id = service_id },
    }
    if
        not ok
        or type(response) ~= "table"
        or response.ServicePortSuggestions == nil
    then
        toast { message = tostring(response), kind = "error" }
        return
    end
    local suggestions = response.ServicePortSuggestions
    ctx.service_port_suggestions = format.port_suggestions_json(suggestions)
    ctx.service_port_suggestions_count = #suggestions
    if #suggestions == 0 then
        toast {
            message = tostring(
                i18n.tr("nenhuma outra porta encontrada no serviço")
            ),
            kind = "info",
        }
    end
end

function M.save_compose(loaded_id: string, content: string): ()
    -- Editor que não carregou ESTE serviço não grava por cima do compose dele.
    if loaded_id ~= ctx.selected_service then
        return
    end
    with_spec(function(spec: any): ()
        if spec.source.Compose then
            spec.source = { Compose = { content = content } }
        end
    end)
end

return M
