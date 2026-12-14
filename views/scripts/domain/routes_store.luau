--!strict
-- domain/routes_store.luau — o Model das rotas próprias (tela Ingress): as
-- rotas do último RouteList, as linhas de caminho do editor aberto e a
-- conversa com a API. Sem toast nem diálogo; só `publish_list` e
-- `publish_rules` escrevem, no store que lhe passam. Quem usa: ingress.vm,
-- route_editor.vm e route_rule.vm (o estado é compartilhado entre os três).

local Api = require("../infra/net/api")
local Protocol = require("../types/protocol")
local SnapshotTypes = require("../types/snapshot")
local M = {}

type Snapshot = SnapshotTypes.Snapshot

-- Uma linha de caminho do editor, como o formulário a guarda (porta em texto).
export type RuleRow = {
    path_prefix: string,
    service_id: string,
    port: string,
    strip_prefix: boolean,
}

export type Option = { id: string, name: string }

-- O formulário do editor de rota (os campos do VM `route_editor`).
export type Form = {
    route_id: string,
    owner_project: string,
    domain_name: string,
    use_tls: boolean,
    editor_mode: string,
    redirect_to: string,
    permanent: boolean,
    auth_on: boolean,
    auth_user: string,
    auth_password: string,
}

-- Um store do app onde se publica (só o `set` importa aqui).
type Target = { set: <U>(fields: U, value: unknown?) -> () }

-- As rotas do último RouteList, por id (o editor parte delas).
local routes_by_id: { [string]: Protocol.Route } = {}
-- As linhas de caminho do editor aberto.
local rule_rows: { RuleRow } = {}
-- Semeia as linhas quando a lista muda (o `disconnect` zera o estado do app
-- com `app_reset()`, e um número repetido não semearia).
local rules_stamp = 0

local function trim(text: string?): string
    return ((text or ""):match("^%s*(.-)%s*$")) :: string
end

local function blank_rule(path_prefix: string): RuleRow
    return {
        path_prefix = path_prefix,
        service_id = "",
        port = "",
        strip_prefix = false,
    }
end

local function services_of(snap: Snapshot?): { SnapshotTypes.SnapshotService }
    return (snap and snap.services) or {}
end

local function service_name(snap: Snapshot?, service_id: string): string
    for _, pair in ipairs(services_of(snap)) do
        if pair.service.id == service_id then
            return pair.service.spec.name
        end
    end
    return service_id
end

function M.project_options(snap: Snapshot?): { Option }
    local options = {}
    local projects: { SnapshotTypes.SnapshotProject } = (
        snap and snap.projects
    ) or {}
    for _, project in ipairs(projects) do
        table.insert(options, { id = project.id, name = project.name })
    end
    return options
end

function M.service_options(snap: Snapshot?, project_id: string): { Option }
    local options = {}
    for _, pair in ipairs(services_of(snap)) do
        if pair.service.spec.project_id == project_id then
            table.insert(
                options,
                { id = pair.service.id, name = pair.service.spec.name }
            )
        end
    end
    return options
end

local function target_label(snap: Snapshot?, route: Protocol.Route): string
    if route.action.Redirect then
        local redirect = route.action.Redirect
        return "↪ "
            .. redirect.to
            .. (redirect.permanent and " (301)" or " (302)")
    end
    local parts = {}
    local forward_rules: { Protocol.PathRule } = (
        route.action.Forward and route.action.Forward.rules
    ) or {}
    for _, rule in ipairs(forward_rules) do
        local part = rule.path_prefix
            .. " → "
            .. service_name(snap, rule.service_id)
        if rule.port then
            part = part .. ":" .. tostring(rule.port)
        end
        if rule.strip_prefix then
            part = part .. i18n.tr(" (sem prefixo)")
        end
        table.insert(parts, part)
    end
    return table.concat(parts, " · ")
end

-- Busca as rotas, guarda por id e devolve as linhas da tabela.
function M.load(api: Api.Client, snap: Snapshot?): { { [string]: string } }
    local response = api:fetch("RouteList")
    local rows = {}
    routes_by_id = {}
    if response and response.Routes then
        for _, route in ipairs(response.Routes) do
            routes_by_id[route.id or ""] = route
            table.insert(rows, {
                id = route.id,
                domain = route.domain,
                target = target_label(snap, route),
                tls = route.tls and "TLS ✓" or "TLS —",
                auth = route.basic_auth and i18n.tr("senha") or "",
            })
        end
    end
    return rows
end

-- Busca as rotas e publica a lista (e a contagem) no store que lhe passam.
function M.publish_list(target: Target, api: Api.Client, snap: Snapshot?): ()
    local rows = M.load(api, snap)
    target.set {
        custom_routes = json.array(rows),
        custom_routes_count = #rows,
    }
end

function M.route(route_id: string): Protocol.Route?
    return routes_by_id[route_id]
end

-- Publica as linhas de caminho no store que lhe passam. Só em abrir,
-- adicionar, remover e trocar de projeto: durante a digitação cada linha
-- guarda o próprio rascunho.
function M.publish_rules(target: Target): ()
    local rows = {}
    for index, rule in ipairs(rule_rows) do
        table.insert(rows, {
            index = tostring(index),
            path_prefix = rule.path_prefix,
            service_id = rule.service_id,
            port = rule.port,
            strip_prefix = rule.strip_prefix == true,
            can_remove = #rule_rows > 1,
        })
    end
    rules_stamp += 1
    target.set {
        route_form_rules = json.array(rows),
        route_rules_stamp = rules_stamp,
    }
end

-- O formulário do editor (nova rota ou a partir de `route`) e as linhas de
-- caminho correspondentes.
function M.open_form(snap: Snapshot?, route: Protocol.Route?): Form
    local form: Form = {
        route_id = "",
        owner_project = "",
        domain_name = "",
        use_tls = true,
        editor_mode = "forward",
        redirect_to = "",
        permanent = true,
        auth_on = false,
        auth_user = "",
        auth_password = "",
    }
    if route == nil then
        local options = M.project_options(snap)
        form.owner_project = options[1] and options[1].id or ""
        rule_rows = { blank_rule("/") }
    else
        local redirect = route.action.Redirect
        form.route_id = route.id or ""
        form.owner_project = route.project_id
        form.domain_name = route.domain
        form.use_tls = route.tls == true
        form.editor_mode = if redirect then "redirect" else "forward"
        form.redirect_to = if redirect then redirect.to else ""
        form.permanent = redirect == nil or redirect.permanent == true
        form.auth_on = route.basic_auth ~= nil
        form.auth_user = if route.basic_auth then route.basic_auth.user else ""
        rule_rows = {}
        local forward_rules: { Protocol.PathRule } = (
            route.action.Forward and route.action.Forward.rules
        ) or {}
        for _, rule in ipairs(forward_rules) do
            table.insert(rule_rows, {
                path_prefix = rule.path_prefix,
                service_id = rule.service_id,
                port = rule.port and tostring(rule.port) or "",
                strip_prefix = rule.strip_prefix == true,
            })
        end
        if #rule_rows == 0 then
            rule_rows = { blank_rule("/") }
        end
    end
    return form
end

-- Trocar de projeto zera o serviço de cada linha (os serviços são do projeto).
function M.reset_rule_services(): ()
    for _, rule in ipairs(rule_rows) do
        rule.service_id = ""
    end
end

function M.rule_add(): ()
    table.insert(rule_rows, blank_rule(""))
end

-- Remove a linha `index_text` (sempre sobra ao menos uma); devolve se removeu.
function M.rule_remove(index_text: string): boolean
    local index = tonumber(index_text)
    if index and rule_rows[index] and #rule_rows > 1 then
        table.remove(rule_rows, index)
        return true
    end
    return false
end

function M.rule_at(index_text: string): RuleRow?
    return rule_rows[tonumber(index_text) or 0]
end

function M.set_rule(
    index_text: string,
    field_name: string,
    value: string | boolean
): ()
    local rule = rule_rows[tonumber(index_text) or 0]
    if rule == nil then
        return
    end
    if field_name == "strip_prefix" then
        rule.strip_prefix = value == true
    elseif type(value) == "string" then
        if field_name == "path_prefix" then
            rule.path_prefix = value
        elseif field_name == "service_id" then
            rule.service_id = value
        elseif field_name == "port" then
            rule.port = value
        end
    end
end

-- Monta a rota a gravar a partir do formulário (o estado do VM do editor).
function M.build_route(form: Form): Protocol.Route
    local action: Protocol.RouteAction
    if form.editor_mode == "redirect" then
        action = {
            Redirect = {
                to = trim(form.redirect_to),
                permanent = form.permanent == true,
            },
        }
    else
        local rules: { Protocol.PathRule } = {}
        for _, rule in ipairs(rule_rows) do
            table.insert(rules, {
                path_prefix = trim(rule.path_prefix),
                service_id = rule.service_id,
                port = tonumber(rule.port),
                strip_prefix = rule.strip_prefix == true,
            })
        end
        action = { Forward = { rules = json.array(rules) } }
    end
    local route: Protocol.Route = {
        id = form.route_id,
        project_id = form.owner_project,
        domain = trim(form.domain_name),
        tls = form.use_tls == true,
        action = action,
    }
    if form.auth_on == true then
        local password = form.auth_password or ""
        -- Senha vazia numa edição = manter a gravada (o campo `password` some
        -- do JSON, que o daemon lê como `None`).
        route.basic_auth = {
            user = trim(form.auth_user),
            password = password ~= "" and password or nil,
        }
    end
    return route
end

-- Devolve o erro (ou nil se gravou).
function M.save(api: Api.Client, route: Protocol.Route): string?
    local _, problem = api:fetch { RouteSave = { route = route } }
    return problem
end

-- Devolve o erro (ou nil se apagou).
function M.delete(api: Api.Client, route_id: string): string?
    local _, problem = api:fetch { RouteDelete = { route_id = route_id } }
    return problem
end

return M
