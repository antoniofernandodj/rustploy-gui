--!strict
-- domain/service_spec.luau — o spec de um serviço: o que fala com a API
-- (ServiceGet → muta → ServiceUpdate) e o que transforma domínios e portas TCP.
-- Não escreve no `ctx`, não abre toast nem diálogo: devolve o resultado e quem
-- chama (handler ou comando de ViewModel) decide o que mostrar.

local Helpers = require("../support/helpers")

local M = {}

-- Busca o spec fresco, aplica `mutate(spec)` e envia o ServiceUpdate. As
-- validações (campo vazio etc.) vêm antes; `mutate` só altera o spec em lugar.
-- O spec vai inteiro de volta: o `/api/rpc` recusa (HTTP 400) um update que
-- omite um campo que o serviço tem gravado.
-- Devolve `ok`, a mensagem de erro e se a falha foi ao carregar o spec.
function M.update(
    api: any,
    service_id: string,
    mutate: (spec: any) -> ()
): (boolean, string?, boolean)
    local get_ok, get_response = api:rpc { ServiceGet = { id = service_id } }
    if not get_ok or not get_response.Service then
        return false, nil, true
    end
    local spec = get_response.Service.spec
    mutate(spec)
    local update_ok, update_response = api:rpc_checked {
        ServiceUpdate = {
            id = service_id,
            spec = spec,
        },
    }
    if not update_ok then
        return false, tostring(update_response), false
    end
    return true, nil, false
end

-- ── Domínios ────────────────────────────────────────────────────────────────

-- Move o domínio legado (domain/tls_enabled) para a lista `domains`.
function M.materialize_domains(spec: any): ()
    if not spec.domains or #spec.domains == 0 then
        local routes = json.array {}
        if spec.domain and spec.domain ~= "" then
            table.insert(
                routes,
                { domain = spec.domain, tls = spec.tls_enabled == true }
            )
        end
        spec.domains = routes
    end
    spec.domain = nil
    spec.tls_enabled = false
end

-- A rota digitada no formulário. Porta vazia (ou que não é número) = a porta
-- do serviço.
function M.domain_route(
    domain_text: string,
    port_text: string,
    tls: boolean
): (any, string?)
    local domain = Helpers.trim(domain_text)
    if domain == "" then
        return nil, i18n.tr("domínio vazio")
    end
    return {
        domain = domain,
        port = tonumber(Helpers.trim(port_text)),
        tls = tls,
    },
        nil
end

-- Acrescenta a rota; o mesmo domínio edita a que existe.
function M.put_domain(spec: any, route: any): ()
    M.materialize_domains(spec)
    for index, existing in ipairs(spec.domains) do
        if existing.domain == route.domain then
            spec.domains[index] = route
            return
        end
    end
    table.insert(spec.domains, route)
end

function M.remove_domain(spec: any, domain: string): ()
    M.materialize_domains(spec)
    local kept = json.array {}
    for _, route in ipairs(spec.domains) do
        if route.domain ~= domain then
            table.insert(kept, route)
        end
    end
    spec.domains = kept
end

-- ── Portas TCP do host (docs/arquivo/plano-multiplas-portas-tcp.md) ─────────
-- Cada porta liga uma porta do host a uma porta do container. Porta do host
-- vazia = "Automática" (sentinela 0: o daemon troca por uma livre da faixa
-- [external_ports] e a libera no firewall).

-- Mesmo idioma de `materialize_domains`: move o `host_port` legado para a
-- lista. O `host_port` **fica** no spec: o `/api/rpc` recusa (HTTP 400) um
-- update que omite um campo que o serviço tem gravado, e o Luau não tem como
-- mandar `null` (um `nil` some do JSON). Ele é só espelho: o daemon o
-- recalcula a partir da lista e, se a lista chegar vazia com o espelho antigo,
-- entende que a última porta foi removida (`clear_stale_mirror` no daemon).
function M.materialize_tcp_ports(spec: any): ()
    if not spec.tcp_ports or #spec.tcp_ports == 0 then
        local routes = json.array {}
        if spec.host_port ~= nil then
            table.insert(routes, { host_port = spec.host_port })
        end
        spec.tcp_ports = routes
    end
end

-- Porta válida (1..65535) ou nil.
function M.parse_port(text: string): number?
    local port = tonumber(Helpers.trim(text))
    if port and port >= 1 and port <= 65535 and port == math.floor(port) then
        return port
    end
    return nil
end

-- O que há de errado com o texto de uma porta do formulário (vazio vale).
function M.host_port_problem(text: string): string?
    if Helpers.trim(text) == "" or M.parse_port(text) then
        return nil
    end
    return i18n.tr(
        "porta do host inválida (1 a 65535, ou vazia para automática)"
    )
end

function M.container_port_problem(text: string): string?
    if Helpers.trim(text) == "" or M.parse_port(text) then
        return nil
    end
    return i18n.tr(
        "porta do container inválida (1 a 65535, ou vazia para a "
            .. "padrão)"
    )
end

-- A rota TCP digitada no formulário.
function M.tcp_route(
    host_text: string,
    container_text: string,
    label_text: string,
    tls: boolean
): (any, string?)
    local problem = M.host_port_problem(host_text)
        or M.container_port_problem(container_text)
    if problem then
        return nil, problem
    end
    local route: any = { host_port = M.parse_port(host_text) or 0, tls = tls }
    route.container_port = M.parse_port(container_text)
    local label = Helpers.trim(label_text)
    if label ~= "" then
        route.label = label
    end
    return route, nil
end

-- Acrescenta a porta; a mesma porta do host (manual) edita a que existe.
function M.put_tcp_port(spec: any, route: any): ()
    M.materialize_tcp_ports(spec)
    for index, existing in ipairs(spec.tcp_ports) do
        if route.host_port ~= 0 and existing.host_port == route.host_port then
            spec.tcp_ports[index] = route
            return
        end
    end
    table.insert(spec.tcp_ports, route)
end

function M.set_tcp_port_tls(
    spec: any,
    host_port: number?,
    enabled: boolean
): ()
    M.materialize_tcp_ports(spec)
    for _, route in ipairs(spec.tcp_ports) do
        if route.host_port == host_port then
            route.tls = enabled
        end
    end
end

function M.remove_tcp_port(spec: any, host_port: number?): ()
    M.materialize_tcp_ports(spec)
    local kept = json.array {}
    for _, route in ipairs(spec.tcp_ports) do
        if route.host_port ~= host_port then
            table.insert(kept, route)
        end
    end
    spec.tcp_ports = kept
end

return M
