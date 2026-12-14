--!strict
-- domains.vm.luau — aba Domains: o que está sendo digitado nos dois
-- formulários (domínio e porta TCP) e os comandos da aba. O que fala com a API
-- e transforma o spec mora em domain/service_spec.luau.

local Protocol = require("../../scripts/types/protocol")
local Stores = require("../../scripts/infra/screen_stores")
local H = {}

local Helpers = require("../../scripts/support/helpers")
local ServiceSpec = require("../../scripts/domain/service_spec")

-- Os handlers do serviço (salvar com toast e refazer o detalhe), pedidos só
-- dentro dos comandos: o topo de um ViewModel é puro.
local function services()
    return require("../../scripts/handlers/services/services")
end

-- A linha de uma lista que chegou por prop, achada por um campo.
local function find_row(
    list: unknown,
    field: string,
    value: string
): { [string]: unknown }?
    -- `type = list`: chega tabela, ou "" antes de o store ter o valor.
    if type(list) ~= "table" then
        return nil
    end
    for _, row in ipairs(list :: { { [string]: unknown } }) do
        if tostring(row[field]) == value then
            return row
        end
    end
    return nil
end

local State = require("../../scripts/infra/state")
local format = require("../../scripts/presentation/format")

-- Sugestões de porta do container, para a aba Domains.
function H.suggest_ports(): ()
    local api = State.api
    local service_id = Stores.selection_service.selected_service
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
    Stores.service.set(
        "service_port_suggestions",
        format.port_suggestions_json(suggestions)
    )
    Stores.service.set { service_port_suggestions_count = #suggestions }
    if #suggestions == 0 then
        toast {
            message = tostring(
                i18n.tr("nenhuma outra porta encontrada no serviço")
            ),
            kind = "info",
        }
    end
end

return {
    state = {
        domain = "",
        port = "",
        tls = false,
        tcp_host_port = "",
        tcp_container_port = "",
        tcp_label = "",
        tcp_tls = false,
    },
    reset_on = { "service_id" },

    validate = {
        domain = function(vm: ServiceDomainsVm)
            local _, problem = ServiceSpec.domain_route(vm.domain, "", false)
            return problem
        end,
        tcp_host_port = function(vm: ServiceDomainsVm)
            return ServiceSpec.host_port_problem(vm.tcp_host_port)
        end,
        tcp_container_port = function(vm: ServiceDomainsVm)
            return ServiceSpec.container_port_problem(vm.tcp_container_port)
        end,
    },

    commands = {
        add_domain = {
            validate = { "domain" },
            run = function(vm: ServiceDomainsVm)
                local route =
                    ServiceSpec.domain_route(vm.domain, vm.port, vm.tls)
                if not route then
                    return
                end
                local saved = services().save_spec(
                    function(spec: Protocol.ServiceSpec)
                        ServiceSpec.put_domain(spec, route)
                    end
                )
                if saved then
                    vm:reset("domain", "port", "tls")
                end
            end,
        },

        remove_domain = function(_vm: ServiceDomainsVm, domain: string)
            if
                not confirm {
                    title = string.format(
                        i18n.tr("Remover o domínio %s?"),
                        domain
                    ),
                    message = i18n.tr(
                        "O domínio deixa de apontar para este serviço agora."
                    ),
                    confirm_label = i18n.tr("Remover"),
                    destructive = true,
                }
            then
                return
            end
            services().save_spec(function(spec: Protocol.ServiceSpec)
                ServiceSpec.remove_domain(spec, domain)
            end)
        end,

        add_tcp_port = {
            validate = { "tcp_host_port", "tcp_container_port" },
            run = function(vm: ServiceDomainsVm)
                local route = ServiceSpec.tcp_route(
                    vm.tcp_host_port,
                    vm.tcp_container_port,
                    vm.tcp_label,
                    vm.tcp_tls
                )
                if not route then
                    return
                end
                local saved = services().save_spec(
                    function(spec: Protocol.ServiceSpec)
                        ServiceSpec.put_tcp_port(spec, route)
                    end
                )
                if saved then
                    vm:reset(
                        "tcp_host_port",
                        "tcp_container_port",
                        "tcp_label",
                        "tcp_tls"
                    )
                end
            end,
        },

        -- Liga/desliga o HTTPS de uma porta
        -- (docs/plano-porta-tcp-com-https.md). Pede confirmação: quem usa a
        -- porta no outro modo deixa de conseguir conectar.
        toggle_tcp_tls = function(vm: ServiceDomainsVm, host_port: string)
            local row = find_row(vm.props.tcp_ports, "host_port", host_port)
            local enabling = not (row ~= nil and row.tls == true)
            local title = enabling
                    and string.format(
                        i18n.tr("Ligar HTTPS na porta %s?"),
                        host_port
                    )
                or string.format(
                    i18n.tr("Desligar HTTPS na porta %s?"),
                    host_port
                )
            local message = enabling
                    and i18n.tr(
                        "O daemon passa a fazer o TLS na entrada com o "
                            .. "certificado do servidor. Quem conecta em "
                            .. "texto puro (HTTP, ou um banco/fila) deixa de "
                            .. "conseguir."
                    )
                or i18n.tr(
                    "A porta volta a repassar os bytes como chegam. Quem "
                        .. "conecta por https:// deixa de conseguir."
                )
            if
                not confirm {
                    title = title,
                    message = message,
                    confirm_label = enabling and i18n.tr("Ligar HTTPS")
                        or i18n.tr("Desligar HTTPS"),
                    destructive = true,
                }
            then
                return
            end
            services().save_spec(function(spec: Protocol.ServiceSpec)
                ServiceSpec.set_tcp_port_tls(
                    spec,
                    tonumber(host_port),
                    enabling
                )
            end)
        end,

        remove_tcp_port = function(_vm: ServiceDomainsVm, host_port: string)
            if
                not confirm {
                    title = string.format(
                        i18n.tr("Remover a porta TCP %s?"),
                        host_port
                    ),
                    message = i18n.tr(
                        "A porta do host deixa de encaminhar para este "
                            .. "serviço agora."
                    ),
                    confirm_label = i18n.tr("Remover"),
                    destructive = true,
                }
            then
                return
            end
            services().save_spec(function(spec: Protocol.ServiceSpec)
                ServiceSpec.remove_tcp_port(spec, tonumber(host_port))
            end)
        end,

        suggest_ports = function(_vm: ServiceDomainsVm)
            H.suggest_ports()
        end,

        -- Clicar numa sugestão preenche a porta do container (e o rótulo, se a
        -- porta tem nome).
        pick_port = function(vm: ServiceDomainsVm, port: string)
            vm.tcp_container_port = Helpers.trim(port)
            local row = find_row(vm.props.suggestions, "port", port)
            local label = row and row.label
            if type(label) == "string" and label ~= "" then
                vm.tcp_label = label
            end
        end,
    },
}
