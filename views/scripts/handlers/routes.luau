--!strict
--!nolint FunctionUnused
-- handlers/routes.luau — rotas próprias na tela Ingress
-- (home/ingress.component.gv): lista, editor num painel e apagar. Uma rota
-- serve um domínio por vários serviços (por caminho), redireciona ou pede
-- senha. Ver docs/arquivo/plano-releases-ambientes-rotas-volumes.md §3.

local State = require("../state")

local M = {}

-- As rotas do último RouteList, por id (o editor parte delas).
local routes_by_id: { [string]: any } = {}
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

-- Todos os serviços do snapshot, com o projeto: o editor filtra pelo projeto
-- escolhido (é um computed do ViewModel).
local function all_services(): { any }
    local options = {}
    local snap = State.snap
    for _, pair in ipairs((snap and snap.services) or {}) do
        table.insert(options, {
            id = pair.service.id,
            name = pair.service.spec.name,
            project_id = pair.service.spec.project_id,
        })
    end
    return options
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

-- Abre o editor: `route` nil = rota nova. O ViewModel do editor parte do JSON.
local function open_editor(route: any?): ()
    ctx.route_project_options = json.array(project_options())
    ctx.route_service_all = json.array(all_services())
    ctx.route_editor_title = if route == nil
        then i18n.tr("Nova rota")
        else i18n.tr("Editar rota")
    ctx.route_editor_route = if route == nil then "" else json.encode(route)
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

function route_editor_close(): ()
    ctx.route_editor_open = false
end

-- O editor gravou: fecha e recarrega a lista.
function M.saved(): ()
    ctx.route_editor_open = false
    M.load()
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
