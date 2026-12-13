--!strict
--!nolint FunctionUnused
-- handlers/services/detail/rename.luau — renomear o serviço (aba General).
-- Parte de handlers/services/services.luau (a fachada); as funções ficam em
-- `M` (detail/hub.luau), a tabela única que os consumidores e os testes
-- enxergam.

local Screens = require("../../../infra/screen_stores")
local Helpers = require("../../../support/helpers")
local with_spec = require("spec_mutation").with_spec
local M = require("hub")

-- on_validation_error do form(name = service_rename): o motor já acendeu o
-- :invalid e publicou {error_edit_service_name}; aqui é só o aviso.
function M.service_rename_show_validation_errors(_erros_json: string?): ()
    toast { message = i18n.tr("Informe o nome do serviço"), kind = "warning" }
end

-- (legado: o botão "Renomear" da aba General foi substituído pelo título
-- editável acima; mantido por referência.)
-- on_submit: só roda com a validação (rules="required") aprovada. Unicidade
-- dentro do projeto é checada no daemon (a mensagem volta no toast).
function M.save_service_name(): ()
    local name = Helpers.trim(Screens.service.edit_service_name)
    if name == "" or name == Screens.service.service_name then
        return
    end
    with_spec(function(spec)
        spec.name = name
    end)
end

-- TODO(portas-tcp): substituídos pela lista de portas
-- (tcp_port_add/tcp_port_delete), 2026-11. Mantidos comentados: editavam o
-- `host_port` único, que agora é só espelho (o campo do formulário não
-- existe mais).
--
-- function domain_hostport_save(): ()
--     with_spec(function(spec: any): ()
--         spec.host_port = tonumber(Helpers.trim(form.host_port))
--     end)
-- end
--
-- function domain_hostport_auto(): ()
--     with_spec(function(spec: any): ()
--         spec.host_port = 0
--     end)
-- end

return M
