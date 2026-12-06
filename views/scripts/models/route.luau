--!strict
-- models/route.luau — uma rota própria do Ingress: do `Route` do protocolo para
-- os campos do editor (texto) e dos campos de volta para o `Route`, mais as
-- chamadas à API. Puro quanto ao `ctx`: não escreve nele nem abre toast.

local Helpers = require("../helpers")

local M = {}

export type Rule = {
    id: string,
    path_prefix: string,
    service_id: string,
    port: string,
    strip_prefix: boolean,
}

export type Form = {
    id: string,
    project_id: string,
    domain: string,
    tls: boolean,
    mode: string,
    to: string,
    permanent: boolean,
    auth_enabled: boolean,
    auth_user: string,
    auth_password: string,
    had_password: boolean,
    rules: { Rule },
}

function M.blank_rule(id: number): Rule
    return {
        id = "r" .. tostring(id),
        path_prefix = "",
        service_id = "",
        port = "",
        strip_prefix = false,
    }
end

-- O editor para uma rota nova (sem projeto escolhido ainda: quem chama põe o
-- primeiro) ou para a que veio do daemon.
function M.form(route: any?, default_project: string): Form
    local rules: { Rule } = {}
    if route == nil then
        local first = M.blank_rule(1)
        first.path_prefix = "/"
        return {
            id = "",
            project_id = default_project,
            domain = "",
            tls = true,
            mode = "forward",
            to = "",
            permanent = true,
            auth_enabled = false,
            auth_user = "",
            auth_password = "",
            had_password = false,
            rules = { first },
        }
    end
    for index, rule in
        ipairs((route.action.Forward and route.action.Forward.rules) or {})
    do
        local row = M.blank_rule(index)
        row.path_prefix = rule.path_prefix
        row.service_id = rule.service_id
        row.port = if rule.port then tostring(rule.port) else ""
        row.strip_prefix = rule.strip_prefix == true
        table.insert(rules, row)
    end
    if #rules == 0 then
        local first = M.blank_rule(1)
        first.path_prefix = "/"
        rules = { first }
    end
    local redirect = route.action.Redirect
    return {
        id = route.id,
        project_id = route.project_id,
        domain = route.domain,
        tls = route.tls == true,
        mode = if redirect then "redirect" else "forward",
        to = if redirect then redirect.to else "",
        permanent = redirect == nil or redirect.permanent == true,
        auth_enabled = route.basic_auth ~= nil,
        auth_user = if route.basic_auth then route.basic_auth.user else "",
        auth_password = "",
        had_password = route.basic_auth ~= nil,
        rules = rules,
    }
end

-- O `Route` do protocolo a partir do editor.
function M.to_route(form: Form): any
    local action: any
    if form.mode == "redirect" then
        action = {
            Redirect = {
                to = Helpers.trim(form.to),
                permanent = Helpers.is_true(form.permanent),
            },
        }
    else
        local rules = {}
        for _, rule in ipairs(form.rules) do
            table.insert(rules, {
                path_prefix = Helpers.trim(rule.path_prefix),
                service_id = rule.service_id,
                port = tonumber(rule.port),
                strip_prefix = rule.strip_prefix == true,
            })
        end
        action = { Forward = { rules = json.array(rules) } }
    end
    local route: any = {
        id = form.id,
        project_id = form.project_id,
        domain = Helpers.trim(form.domain),
        tls = Helpers.is_true(form.tls),
        action = action,
    }
    if Helpers.is_true(form.auth_enabled) then
        -- Senha vazia numa edição = manter a gravada (o campo `password` some
        -- do JSON, que o daemon lê como `None`).
        route.basic_auth = {
            user = Helpers.trim(form.auth_user),
            password = if form.auth_password ~= ""
                then form.auth_password
                else nil,
        }
    end
    return route
end

-- Devolve o erro (ou nil se gravou).
function M.save(api: any, route: any): string?
    local ok, response = api:rpc_checked { RouteSave = { route = route } }
    if ok then
        return nil
    end
    return tostring(response)
end

return M
