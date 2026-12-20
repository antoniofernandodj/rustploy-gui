--!nonstrict
-- As regras da seleção múltipla do Explorador: o que cada gesto escolhe e o
-- que o menu de um grupo oferece.

local Selection = require("presentation/explorer_selection")

local ORDER = { "a", "b", "c", "d" }

local function gesture(source, keys, modifiers)
    local with = modifiers or {}
    return {
        source = source,
        keys = keys,
        ctrl = with.ctrl == true,
        shift = with.shift == true,
        order = ORDER,
    }
end

local function applied(sent, selection, anchor)
    local paths, next_anchor =
        Selection.apply(sent, selection or {}, anchor or "")
    return table.concat(paths, ",") .. "|" .. next_anchor
end

local function items(...)
    local out = {}
    for _, kind in { ... } do
        table.insert(out, {
            kind = if kind == "paused" then "job" else kind,
            enabled = kind ~= "paused",
        })
    end
    return out
end

local function ids(list)
    local out = {}
    for _, action in Selection.actions(list) do
        table.insert(out, action.id .. ":" .. action.count)
    end
    return table.concat(out, " ")
end

--- um clique simples troca a seleção e vira a âncora
function test_gesto__clique_troca()
    assert_eq(applied(gesture("click", { "b" }), { "a", "c" }, "a"), "b|b")
end

--- Ctrl+clique liga e desliga um item, sem mexer nos outros
function test_gesto__ctrl_alterna()
    assert_eq(
        applied(gesture("click", { "c" }, { ctrl = true }), { "a" }, "a"),
        "a,c|c"
    )
    assert_eq(
        applied(gesture("click", { "a" }, { ctrl = true }), { "a", "c" }, "c"),
        "c|a"
    )
end

--- Shift+clique pega da âncora até o item, nos dois sentidos, e mantém a
--- âncora
function test_gesto__shift_pega_o_intervalo()
    local shift = { shift = true }
    assert_eq(
        applied(gesture("click", { "d" }, shift), { "b" }, "b"),
        "b,c,d|b"
    )
    assert_eq(
        applied(gesture("click", { "a" }, shift), { "b", "c", "d" }, "b"),
        "a,b|b"
    )
end

--- Shift sem âncora é um clique comum
function test_gesto__shift_sem_ancora()
    assert_eq(applied(gesture("click", { "c" }, { shift = true })), "c|c")
end

--- o laço troca a seleção; com Ctrl, soma
function test_gesto__laco()
    assert_eq(applied(gesture("rect", { "b", "c" }), { "a" }, "a"), "b,c|b")
    assert_eq(
        applied(gesture("rect", { "c", "a" }, { ctrl = true }), { "a" }, "a"),
        "a,c|c"
    )
end

--- clicar no vazio desfaz a escolha, menos com Ctrl
function test_gesto__vazio_desfaz()
    assert_eq(applied(gesture("background", {}), { "a", "b" }, "a"), "|")
    assert_eq(
        applied(gesture("background", {}, { ctrl = true }), { "a" }, "a"),
        "a|"
    )
end

--- o grupo dos itens escolhidos
function test_grupo()
    assert_eq(Selection.group({}), "none")
    assert_eq(Selection.group(items("service", "service")), "services")
    assert_eq(Selection.group(items("job")), "jobs")
    assert_eq(Selection.group(items("project", "environment")), "folders")
    assert_eq(Selection.group(items("service", "job")), "mixed")
    assert_eq(Selection.group(items("projects_root")), "mixed")
end

--- serviços: nada de job, e recortar não aparece
function test_acoes__servicos()
    assert_eq(
        ids(items("service", "service", "service")),
        "deploy:3 reload:3 stop:3 copy:3 export:3 pin_desktop:3 "
            .. "delete_service:3"
    )
end

--- serviços da Infra não se copiam
function test_acoes__infra()
    assert_eq(
        ids(items("infra_item", "infra_item")),
        "deploy:2 reload:2 stop:2 export:2 pin_desktop:2 delete_service:2"
    )
end

--- jobs: pausar e ativar contam só quem muda
function test_acoes__jobs()
    assert_eq(
        ids(items("job", "job", "paused")),
        "run_now:3 pause_job:2 enable_job:1 cut:3 copy:3 pin_desktop:3 "
            .. "delete_job:3"
    )
    assert_eq(
        ids(items("job", "job")),
        "run_now:2 pause_job:2 cut:2 copy:2 pin_desktop:2 delete_job:2"
    )
end

--- misto: só o que vale para todos
function test_acoes__mistas()
    assert_eq(ids(items("service", "job")), "copy:2 pin_desktop:2")
    assert_eq(ids(items("service", "project")), "pin_desktop:2")
    assert_eq(ids(items("service", "projects_root")), "")
end

--- uma linha separa as seções, sem sobrar no começo
function test_acoes__separadores()
    local function separated(list)
        local out = {}
        for _, action in Selection.actions(list) do
            if action.separated then
                table.insert(out, action.id)
            end
        end
        return table.concat(out, ",")
    end
    assert_eq(separated(items("service", "service")), "copy,delete_service")
    assert_eq(separated(items("job", "job")), "cut,delete_job")
    assert_eq(separated(items("service", "job")), "")
end

--- o motivo de uma ação não valer
function test_bloqueio()
    assert_nil(Selection.blocked_reason("stop", items("service", "service")))
    assert_eq(
        Selection.blocked_reason("stop", items("service", "job")),
        "mixed"
    )
    assert_eq(
        Selection.blocked_reason("rename", items("service", "service")),
        "single"
    )
    assert_eq(Selection.blocked_reason("stop", {}), "empty")
end

--- o botão azul segue o grupo
function test_botao_principal()
    assert_eq(Selection.main_action(items("service", "infra_item")), "deploy")
    assert_eq(Selection.main_action(items("job", "job")), "run_now")
    assert_eq(Selection.main_action(items("service", "job")), "")
end
