--!strict
-- handlers/shell/history.luau — a pilha do "voltar" (Backspace, Alt+← e o
-- botão "voltar" do mouse; o motor chama `on_back()`, em nav.luau).
--
-- O app tem UMA tela: a visão, o serviço, o projeto e as abas são campos de
-- store, e a pilha de telas do motor fica sempre vazia. Quem sabe o caminho
-- percorrido é este módulo: cada troca de visão empilha um retrato dessas
-- chaves ANTES de mudá-las, e voltar desempilha e restaura.
--
-- Telas com dados buscados (o detalhe de um serviço, a lista de um projeto)
-- não se restauram só pelas chaves — os stores ainda guardam o detalhe do
-- ÚLTIMO serviço aberto. Quem as abre registra um `register(view, restaurar)`
-- que as reabre pelo mesmo caminho do clique; durante o voltar `replaying`
-- impede que essa reabertura empilhe de novo.

local Screens = require("../../infra/screen_stores")

local History = {}

-- O retrato usa o nome curto (`snap.selected_service`), que é o que os
-- restauradores leem; cada nome aponta para o store e o campo onde mora.
type Snapshot = { [string]: string }
type Entry = { name: string, store: any, field: string }

local function entry(name: string, store: any, field: string?): Entry
    return { name = name, store = store, field = field or name }
end

local KEYS: { Entry } = {
    entry("view", Screens.navigation),
    entry("selected_service", Screens.selection_service),
    entry("selected_project_id", Screens.selection_project),
    entry("tab", Screens.navigation),
    entry("project_tab", Screens.project_services),
    entry("runtime_tab", Screens.runtime_shared),
    entry("deploy_engine_tab", Screens.deploy_engine),
    entry("ingress_tab", Screens.ingress),
    entry("selected_job", Screens.selection_job),
    entry("job_tab", Screens.job),
    entry("job_section", Screens.shell),
    entry("settings_tab", Screens.settings),
}
local MAX_DEPTH = 50

local stack: { Snapshot } = {}
local restorers: { [string]: (Snapshot) -> () } = {}
local replaying = false

local function snapshot(): Snapshot
    local snap: Snapshot = {}
    for _, e in ipairs(KEYS) do
        snap[e.name] = tostring(e.store[e.field] or "")
    end
    return snap
end

local function same(a: Snapshot, b: Snapshot): boolean
    for _, e in ipairs(KEYS) do
        if a[e.name] ~= b[e.name] then
            return false
        end
    end
    return true
end

--- Empilha o estado atual. Chame ANTES de mudar `view` e companhia.
function History.push(): ()
    if replaying then
        return
    end
    local snap = snapshot()
    if snap.view == "" then
        return
    end
    local top = stack[#stack]
    if top and same(top, snap) then
        return
    end
    table.insert(stack, snap)
    if #stack > MAX_DEPTH then
        table.remove(stack, 1)
    end
end

--- Reabre a visão `view` pelo caminho do clique (ver o cabeçalho).
function History.register(view: string, restore: (Snapshot) -> ()): ()
    restorers[view] = restore
end

--- Volta uma visão. `false` se a pilha estava vazia.
function History.back(): boolean
    local snap = table.remove(stack)
    if not snap then
        return false
    end
    replaying = true
    local ok, err = pcall(function()
        local restore = restorers[snap.view]
        if restore then
            restore(snap)
        else
            for _, e in ipairs(KEYS) do
                e.store[e.field] = snap[e.name]
            end
        end
    end)
    replaying = false
    if not ok then
        error(err, 0)
    end
    return true
end

--- Esquece os retratos que apontam para `id` em `name` (o item foi removido;
--- `name` é o nome curto do retrato, como `selected_service`).
function History.drop(name: string, id: string): ()
    for i = #stack, 1, -1 do
        if stack[i][name] == id then
            table.remove(stack, i)
        end
    end
end

function History.clear(): ()
    stack = {}
end

function History.size(): number
    return #stack
end

return History
