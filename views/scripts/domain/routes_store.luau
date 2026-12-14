--!strict
-- domain/routes_store.luau — o Model das rotas próprias (tela Ingress): as
-- rotas do último RouteList, as linhas de caminho do editor aberto e a
-- conversa com a API. Sem toast nem diálogo; só `publish_list` e
-- `publish_rules` escrevem, no store que lhe passam. Quem usa: ingress.vm,
-- route_editor.vm e route_rule.vm (o estado é compartilhado entre os três).

local M = {}

-- As rotas do último RouteList, por id (o editor parte delas).
local routes_by_id: { [string]: any } = {}
-- As linhas de caminho do editor aberto.
local rule_rows: { any } = {}
-- Semeia as linhas quando a lista muda (o `disconnect` zera o estado do app
-- com `app_reset()`, e um número repetido não semearia).
local rules_stamp = 0

local function trim(text: string?): string
    return ((text or ""):match("^%s*(.-)%s*$")) :: string
end

local function blank_rule(path_prefix: string): any
    return {
        path_prefix = path_prefix,
        service_id = "",
        port = "",
        strip_prefix = false,
    }
end

local function service_name(snap: any, service_id: string): string
    for _, pair in ipairs((snap and snap.services) or {}) do
        if pair.service.id == service_id then
            return pair.service.spec.name
        end
    end
    return service_id
end

function M.project_options(snap: any): { any }
    local options = {}
    for _, project in ipairs((snap and snap.projects) or {}) do
        table.insert(options, { id = project.id, name = project.name })
    end
    return options
end

function M.service_options(snap: any, project_id: string): { any }
    local options = {}
    for _, pair in ipairs((snap and snap.services) or {}) do
        if pair.service.spec.project_id == project_id then
            table.insert(
                options,
                { id = pair.service.id, name = pair.service.spec.name }
            )
        end
    end
    return options
end

local function target_label(snap: any, route: any): string
    if route.action.Redirect then
        local redirect = route.action.Redirect
        return "↪ "
            .. redirect.to
            .. (redirect.permanent and " (301)" or " (302)")
    end
    local parts = {}
    for _, rule in
        ipairs((route.action.Forward and route.action.Forward.rules) or {})
    do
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
function M.load(api: any, snap: any): { any }
    local ok, response = api:rpc("RouteList")
    local rows = {}
    routes_by_id = {}
    if ok and response.Routes then
        for _, route in ipairs(response.Routes) do
            routes_by_id[route.id] = route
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
function M.publish_list(target: any, api: any, snap: any): ()
    local rows = M.load(api, snap)
    target.set {
        custom_routes = json.array(rows),
        custom_routes_count = #rows,
    }
end

function M.route(route_id: string): any?
    return routes_by_id[route_id]
end

-- Publica as linhas de caminho no store que lhe passam. Só em abrir,
-- adicionar, remover e trocar de projeto: durante a digitação cada linha
-- guarda o próprio rascunho.
function M.publish_rules(target: any): ()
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
function M.open_form(snap: any, route: any?): any
    local form: any = {}
    if route == nil then
        local options = M.project_options(snap)
        form.route_id = ""
        form.owner_project = options[1] and options[1].id or ""
        form.domain_name = ""
        form.use_tls = true
        form.editor_mode = "forward"
        form.redirect_to = ""
        form.permanent = true
        form.auth_on = false
        form.auth_user = ""
        rule_rows = { blank_rule("/") }
    else
        form.route_id = route.id
        form.owner_project = route.project_id
        form.domain_name = route.domain
        form.use_tls = route.tls == true
        form.editor_mode = route.action.Redirect and "redirect" or "forward"
        form.redirect_to = route.action.Redirect and route.action.Redirect.to
            or ""
        form.permanent = (
            route.action.Redirect == nil
            or route.action.Redirect.permanent == true
        )
        form.auth_on = route.basic_auth ~= nil
        form.auth_user = route.basic_auth and route.basic_auth.user or ""
        rule_rows = {}
        for _, rule in
            ipairs((route.action.Forward and route.action.Forward.rules) or {})
        do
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

function M.rule_at(index_text: any): any
    return rule_rows[tonumber(index_text) or 0]
end

function M.set_rule(index_text: string, field_name: string, value: any): ()
    local rule = rule_rows[tonumber(index_text) or 0]
    if rule then
        rule[field_name] = value
    end
end

local function is_true(value: any): boolean
    return value == true or value == "true"
end

-- Monta a rota a gravar a partir do formulário (o estado do VM do editor).
function M.build_route(form: any): any
    local action: any
    if form.editor_mode == "redirect" then
        action = {
            Redirect = {
                to = trim(form.redirect_to),
                permanent = is_true(form.permanent),
            },
        }
    else
        local rules = {}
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
    local route: any = {
        id = form.route_id or "",
        project_id = form.owner_project or "",
        domain = trim(form.domain_name),
        tls = is_true(form.use_tls),
        action = action,
    }
    if is_true(form.auth_on) then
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

function M.save(api: any, route: any): (boolean, any)
    return api:rpc_checked { RouteSave = { route = route } }
end

function M.delete(api: any, route_id: string): (boolean, any)
    return api:rpc_checked { RouteDelete = { route_id = route_id } }
end

return M
