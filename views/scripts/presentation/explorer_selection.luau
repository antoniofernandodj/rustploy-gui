--!strict
-- presentation/explorer_selection.luau — as regras da seleção do Explorador:
-- o que um clique (com Ctrl ou Shift) escolhe, que grupo os itens escolhidos
-- formam e quais ações valem para todos. Função pura: não chama a API nem
-- grava em store. Quem executa é handlers/shell/explorer_group.luau.

local M = {}

--- O que a regra precisa saber de um item escolhido.
export type Item = { kind: string, enabled: boolean }

export type Group =
    "none"
    | "services"
    | "infra"
    | "jobs"
    | "folders"
    | "links"
    | "mixed"

--- Uma entrada do menu de um grupo. `separated` pede uma linha antes dela.
export type Action = {
    id: string,
    count: number,
    separated: boolean,
}

--- O que a `surface` avisa (glacier-ui): o gesto, os itens dele e a ordem em
--- que a pasta os mostra.
export type Gesture = {
    source: string,
    keys: { string },
    ctrl: boolean,
    shift: boolean,
    order: { string },
}

export type Block = "empty" | "mixed" | "single"

local PINNABLE: { [string]: boolean } = {
    project = true,
    environment = true,
    service = true,
    job = true,
    infra_item = true,
}

-- ── O que um gesto escolhe ───────────────────────────────────────────────

local function position_of(list: { string }, wanted: string): number?
    for position, path in ipairs(list) do
        if path == wanted then
            return position
        end
    end
    return nil
end

local function set_of(list: { string }): { [string]: boolean }
    local out: { [string]: boolean } = {}
    for _, path in ipairs(list) do
        out[path] = true
    end
    return out
end

-- Os escolhidos na ordem em que a pasta os mostra.
local function in_order(
    order: { string },
    chosen: { [string]: boolean }
): { string }
    local out = {}
    for _, path in ipairs(order) do
        if chosen[path] then
            table.insert(out, path)
        end
    end
    return out
end

--- A seleção depois do gesto e a âncora de um próximo Shift+clique.
function M.apply(
    gesture: Gesture,
    selection: { string },
    anchor: string
): ({ string }, string)
    local keys, order = gesture.keys, gesture.order
    local first = keys[1] or ""
    if gesture.source == "background" or first == "" then
        -- Um laço vazio com Ctrl não desfaz o que já estava escolhido.
        return if gesture.ctrl then selection else {}, ""
    end
    local from = position_of(order, anchor)
    local to = position_of(order, first)
    if gesture.source == "click" and gesture.shift and from and to then
        local range = if gesture.ctrl then set_of(selection) else {}
        for position = math.min(from, to), math.max(from, to) do
            range[order[position]] = true
        end
        return in_order(order, range), anchor
    end
    if gesture.ctrl or (gesture.source == "rect" and gesture.shift) then
        local chosen = set_of(selection)
        for _, path in ipairs(keys) do
            -- O clique alterna; o laço soma.
            chosen[path] = gesture.source == "rect" or not chosen[path]
        end
        return in_order(order, chosen), first
    end
    return in_order(order, set_of(keys)), first
end

-- ── Que grupo os itens formam ────────────────────────────────────────────

local GROUP_OF_KIND: { [string]: Group } = {
    service = "services",
    infra_item = "infra",
    job = "jobs",
    project = "folders",
    environment = "folders",
    infra_link = "links",
}

function M.group(items: { Item }): Group
    local found: Group = "none"
    for _, item in ipairs(items) do
        local group: Group = GROUP_OF_KIND[item.kind] or "mixed"
        if found == "none" then
            found = group
        elseif found ~= group then
            return "mixed"
        end
    end
    return found
end

--- Se a ação é dos serviços: os de um projeto e os da Infra, juntos ou não.
local function all_services(items: { Item }): boolean
    for _, item in ipairs(items) do
        if item.kind ~= "service" and item.kind ~= "infra_item" then
            return false
        end
    end
    return #items > 0
end

local function all_of(
    items: { Item },
    accepted: (item: Item) -> boolean
): boolean
    for _, item in ipairs(items) do
        if not accepted(item) then
            return false
        end
    end
    return #items > 0
end

local function count_of(
    items: { Item },
    accepted: (item: Item) -> boolean
): number
    local total = 0
    for _, item in ipairs(items) do
        if accepted(item) then
            total += 1
        end
    end
    return total
end

local function is_job(item: Item): boolean
    return item.kind == "job"
end

local function is_copyable(item: Item): boolean
    return item.kind == "service" or item.kind == "job"
end

local function is_pinnable(item: Item): boolean
    return PINNABLE[item.kind] == true
end

-- ── O que vale para o grupo ──────────────────────────────────────────────

-- Cada ação de grupo, na ordem do menu: quantos itens ela alcança (0 = não
-- cabe) e se abre uma seção nova.
type Rule = {
    id: string,
    starts_section: boolean,
    reach: (items: { Item }) -> number,
}

local function when(
    test: (items: { Item }) -> boolean
): (items: { Item }) -> number
    return function(items)
        return if test(items) then #items else 0
    end
end

local function only_jobs(items: { Item }): boolean
    return all_of(items, is_job)
end

local RULES: { Rule } = {
    {
        id = "deploy",
        starts_section = false,
        reach = when(all_services),
    },
    {
        id = "reload",
        starts_section = false,
        reach = when(all_services),
    },
    {
        id = "stop",
        starts_section = false,
        reach = when(all_services),
    },
    {
        id = "run_now",
        starts_section = false,
        reach = when(only_jobs),
    },
    {
        id = "pause_job",
        starts_section = false,
        reach = function(items)
            return if only_jobs(items)
                then count_of(items, function(item)
                    return item.enabled
                end)
                else 0
        end,
    },
    {
        id = "enable_job",
        starts_section = false,
        reach = function(items)
            return if only_jobs(items)
                then count_of(items, function(item)
                    return not item.enabled
                end)
                else 0
        end,
    },
    {
        id = "cut",
        starts_section = true,
        -- Um serviço não muda de projeto.
        reach = when(only_jobs),
    },
    {
        id = "copy",
        starts_section = true,
        reach = when(function(items)
            return all_of(items, is_copyable)
        end),
    },
    {
        id = "export",
        starts_section = false,
        reach = when(all_services),
    },
    {
        id = "pin_desktop",
        starts_section = false,
        reach = when(function(items)
            return all_of(items, is_pinnable)
        end),
    },
    {
        id = "delete_service",
        starts_section = true,
        reach = when(all_services),
    },
    {
        id = "delete_job",
        starts_section = true,
        reach = when(only_jobs),
    },
}

--- As ações que valem para o grupo inteiro, na ordem do menu.
function M.actions(items: { Item }): { Action }
    local out: { Action } = {}
    local pending_section = false
    local in_section = false
    for _, rule in ipairs(RULES) do
        local count = rule.reach(items)
        -- `cut` e `copy` pedem a mesma seção: só a primeira abre a linha.
        if rule.starts_section and rule.id ~= "copy" then
            pending_section = true
            in_section = false
        elseif rule.id == "copy" and not in_section then
            pending_section = true
        end
        if count > 0 then
            table.insert(out, {
                id = rule.id,
                count = count,
                separated = pending_section and #out > 0,
            })
            pending_section = false
            in_section = true
        end
    end
    return out
end

--- Se `action` é uma das ações de grupo.
function M.is_group_action(action: string): boolean
    for _, rule in ipairs(RULES) do
        if rule.id == action then
            return true
        end
    end
    return false
end

--- Por que a ação não vale para estes itens (nil = vale): nada escolhido, um
--- grupo misto demais ou uma ação de um item só.
function M.blocked_reason(action: string, items: { Item }): Block?
    if #items == 0 then
        return "empty"
    end
    for _, rule in ipairs(RULES) do
        if rule.id == action then
            return if rule.reach(items) > 0 then nil else "mixed"
        end
    end
    return "single"
end

--- A ação do botão azul da barra para o grupo: "" quando nenhuma vale.
function M.main_action(items: { Item }): string
    if all_services(items) then
        return "deploy"
    elseif only_jobs(items) then
        return "run_now"
    end
    return ""
end

return M
