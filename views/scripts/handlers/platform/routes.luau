--!strict
--!nolint FunctionUnused
-- handlers/platform/routes.luau — rotas próprias na tela Ingress
-- (home/ingress.component.gv): lista, editor num painel e apagar. Uma rota
-- serve um domínio por vários serviços (por caminho), redireciona ou pede
-- senha. Ver docs/arquivo/plano-releases-ambientes-rotas-volumes.md §3.

local State = require("../../infra/state")
local Helpers = require("../../support/helpers")

local M = {}

-- As rotas do último RouteList, por id (o editor parte delas).
local routes_by_id: { [string]: any } = {}
-- As linhas de caminho do editor aberto.
local rule_rows: { any } = {}

local function service_name(service_id: string): string
    local snap = State.snap
    for _, pair in ipairs((snap and snap.services) or {}) do
        if pair.service.id == service_id then
            return pair.service.spec.name
        end
    end
    return service_id
end

local function project_options(): { any }
    local options = {}
    local snap = State.snap
    for _, project in ipairs((snap and snap.projects) or {}) do
        table.insert(options, { id = project.id, name = project.name })
    end
    return options
end

local function service_options(project_id: string): { any }
    local options = {}
    local snap = State.snap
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

-- Contadores do script: `session` semeia o editor a cada abertura e `stamp`
-- semeia as linhas quando a lista muda (o `disconnect` apaga o ctx, e um
-- número repetido não semearia).
local editor_session = 0
local rules_stamp = 0

-- Só em abrir, adicionar, remover e trocar de projeto: durante a digitação cada
-- linha guarda o próprio rascunho.
function M.publish_rules(): ()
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
    ctx.route_form_rules = json.array(rows)
    rules_stamp += 1
    ctx.route_rules_stamp = rules_stamp
end

local function target_label(route: any): string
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
            .. service_name(rule.service_id)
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

function M.load(): ()
    local api = State.api
    if not api then
        return
    end
    local list_ok, list_response = api:rpc("RouteList")
    local rows = {}
    routes_by_id = {}
    if list_ok and list_response.Routes then
        for _, route in ipairs(list_response.Routes) do
            routes_by_id[route.id] = route
            table.insert(rows, {
                id = route.id,
                domain = route.domain,
                target = target_label(route),
                tls = route.tls and "TLS ✓" or "TLS —",
                auth = route.basic_auth and i18n.tr("senha") or "",
            })
        end
    end
    ctx.custom_routes = json.array(rows)
    ctx.custom_routes_count = #rows
end

local function open_editor(route: any?): ()
    ctx.route_project_options = json.array(project_options())
    ctx.route_editor_error = ""
    local form: any = {}
    if route == nil then
        local options = project_options()
        local project_id = options[1] and options[1].id or ""
        ctx.route_editor_title = i18n.tr("Nova rota")
        form.route_id = ""
        form.owner_project = project_id
        form.domain_name = ""
        form.use_tls = true
        form.editor_mode = "forward"
        form.redirect_to = ""
        form.permanent = true
        form.auth_on = false
        form.auth_user = ""
        rule_rows = {
            {
                path_prefix = "/",
                service_id = "",
                port = "",
                strip_prefix = false,
            },
        }
    else
        ctx.route_editor_title = i18n.tr("Editar rota")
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
        form.auth_user = route.basic_auth and route.basic_auth.user
            or ""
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
            rule_rows = {
                {
                    path_prefix = "/",
                    service_id = "",
                    port = "",
                    strip_prefix = false,
                },
            }
        end
    end
    ctx.route_service_options =
        json.array(service_options(form.owner_project or ""))
    M.publish_rules()
    ctx.route_editor_seed = json.encode(form)
    editor_session += 1
    ctx.route_editor_session = editor_session
    ctx.route_editor_open = true
end

function route_new(): ()
    open_editor(nil)
end

function route_edit(route_id: string): ()
    local route = routes_by_id[route_id]
    if route then
        open_editor(route)
    end
end

function M.project_changed(project_id: string): ()
    ctx.route_service_options = json.array(service_options(project_id or ""))
    for _, rule in ipairs(rule_rows) do
        rule.service_id = ""
    end
    M.publish_rules()
end

function M.rule_add(): ()
    table.insert(
        rule_rows,
        { path_prefix = "", service_id = "", port = "", strip_prefix = false }
    )
    M.publish_rules()
end

function M.rule_remove(index_text: string): ()
    local index = tonumber(index_text)
    if index and rule_rows[index] and #rule_rows > 1 then
        table.remove(rule_rows, index)
        M.publish_rules()
    end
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

function M.save(form: any): ()
    local api = State.api
    if not api then
        return
    end
    local action: any
    if form.editor_mode == "redirect" then
        action = {
            Redirect = {
                to = (form.redirect_to or ""):match("^%s*(.-)%s*$"),
                permanent = Helpers.is_true(form.permanent),
            },
        }
    else
        local rules = {}
        for _, rule in ipairs(rule_rows) do
            table.insert(rules, {
                path_prefix = (rule.path_prefix or ""):match("^%s*(.-)%s*$"),
                service_id = rule.service_id,
                port = tonumber(rule.port),
                strip_prefix = rule.strip_prefix == true,
            })
        end
        action = { Forward = { rules = json.array(rules) } }
    end
    local auth_enabled = Helpers.is_true(form.auth_on)
    local route: any = {
        id = form.route_id or "",
        project_id = form.owner_project or "",
        domain = (form.domain_name or ""):match("^%s*(.-)%s*$"),
        tls = Helpers.is_true(form.use_tls),
        action = action,
    }
    if auth_enabled then
        local password = form.auth_password or ""
        -- Senha vazia numa edição = manter a gravada (o campo `password` some do
        -- JSON, que o daemon lê como `None`).
        route.basic_auth = {
            user = (form.auth_user or ""):match("^%s*(.-)%s*$"),
            password = password ~= "" and password or nil,
        }
    end
    local save_ok, save_response =
        api:rpc_checked { RouteSave = { route = route } }
    if save_ok then
        toast {
            message = string.format(i18n.tr("rota %s salva"), route.domain),
            kind = "success",
        }
        ctx.route_editor_open = false
        M.load()
    else
        ctx.route_editor_error = tostring(save_response)
    end
end

function route_delete(route_id: string): ()
    local route = routes_by_id[route_id]
    if not route then
        return
    end
    local confirmed = confirm {
        title = string.format(i18n.tr("Apagar a rota de %s?"), route.domain),
        message = i18n.tr(
            "O domínio passa a responder 404 até outra rota ou serviço assumi-lo."
        ),
        confirm_label = i18n.tr("Apagar"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    local api = State.api
    if not api then
        return
    end
    local delete_ok, delete_response =
        api:rpc_checked { RouteDelete = { route_id = route_id } }
    if delete_ok then
        toast {
            message = string.format(i18n.tr("rota %s apagada"), route.domain),
            kind = "success",
        }
        M.load()
    else
        toast { message = tostring(delete_response), kind = "error" }
    end
end

return M
