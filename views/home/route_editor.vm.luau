--!strict
-- route_editor.vm.luau — o editor de rota própria do Ingress: projeto, domínio,
-- TLS, as linhas de caminho (ou o redirecionamento) e a senha. O componente só
-- existe enquanto o editor está aberto, então o estado nasce da rota recebida
-- (prop `route`, em JSON; vazia = rota nova) a cada abertura. A lista de linhas
-- é estado do ViewModel: cada linha tem um `id` estável para o `each`.

local Route = require("../scripts/models/route")

local function decode(value: any): any
    if type(value) == "string" then
        return if value == "" then nil else json.decode(value)
    end
    return value
end

local function services_json(vm: any): { any }
    return decode(vm.props.services) or {}
end

-- Só os serviços do projeto escolhido (estado, não computed: uma lista nova a
-- cada cálculo não estabiliza).
local function services_of(vm: any): { any }
    local options = json.array({})
    for _, service in ipairs(services_json(vm)) do
        if service.project_id == vm.project_id then
            table.insert(options, service)
        end
    end
    return options
end

local function rule_index(rules: { any }, id: string): number?
    for index, rule in ipairs(rules) do
        if rule.id == id then
            return index
        end
    end
    return nil
end

-- Próximo id de linha: maior número já usado + 1.
local function next_rule_id(rules: { any }): number
    local highest = 0
    for _, rule in ipairs(rules) do
        highest = math.max(highest, tonumber(string.sub(rule.id, 2)) or 0)
    end
    return highest + 1
end

return viewmodel {
    state = {
        id = "",
        project_id = "",
        domain = "",
        tls = true,
        mode = "forward",
        to = "",
        permanent = true,
        auth_enabled = false,
        auth_user = "",
        auth_password = "",
        had_password = false,
        rules = json.array({}),
        service_options = json.array({}),
        problem = "",
    },
    reset_on = { "route" },

    init = function(vm)
        local projects = decode(vm.props.projects) or {}
        local default_project = if projects[1] then projects[1].id else ""
        local form = Route.form(decode(vm.props.route), default_project)
        for name, value in form do
            vm[name] = value
        end
        vm.service_options = services_of(vm)
    end,

    computed = {
        can_remove_rule = function(vm)
            return #vm.rules > 1
        end,
    },

    commands = {
        pick_project = function(vm, project_id: string)
            vm.project_id = project_id or ""
            vm.service_options = services_of(vm)
            -- Os serviços de outro projeto não valem mais.
            local rules = vm.rules
            for _, rule in ipairs(rules) do
                rule.service_id = ""
            end
            vm.rules = rules
        end,

        pick_mode = function(vm, mode: string)
            vm.mode = if mode == "redirect" then "redirect" else "forward"
        end,

        add_rule = function(vm)
            local rules = vm.rules
            table.insert(rules, Route.blank_rule(next_rule_id(rules)))
            vm.rules = rules
        end,

        remove_rule = function(vm, id: string)
            local rules = vm.rules
            local index = rule_index(rules, id)
            if index and #rules > 1 then
                table.remove(rules, index)
                vm.rules = rules
            end
        end,

        set_rule = function(vm, id: string, field: string, value: any)
            local rules = vm.rules
            local index = rule_index(rules, id)
            if index then
                rules[index][field] = value
                vm.rules = rules
            end
        end,

        save = function(vm)
            local api = require("../scripts/state").api
            if not api then
                return
            end
            local rules: { any } = {}
            for _, rule in ipairs(vm.rules) do
                table.insert(rules, rule)
            end
            local route = Route.to_route({
                id = vm.id,
                project_id = vm.project_id,
                domain = vm.domain,
                tls = vm.tls,
                mode = vm.mode,
                to = vm.to,
                permanent = vm.permanent,
                auth_enabled = vm.auth_enabled,
                auth_user = vm.auth_user,
                auth_password = vm.auth_password,
                had_password = vm.had_password,
                rules = rules,
            })
            local problem = Route.save(api, route)
            if problem ~= nil then
                vm.problem = problem
                return
            end
            toast {
                message = string.format(i18n.tr("rota %s salva"), route.domain),
                kind = "success",
            }
            require("../scripts/handlers/routes").saved()
        end,
    },
}
