--!nonstrict
-- A área de trabalho numa grade só: a leitura do layout antigo, o arrasto que
-- empurra e o que fica guardado.

local component = require("stores_de_tela").wrap(component)

local CHAVE = "desktop_layout:https___exemplo.test_9797"

local function nova(layout)
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:eval(string.format(
        [[
            local State = require("infra/state")
            State.snap = {
                projects = {
                    { id = "p_a", name = "alfa", created_at = "2026-01-01" },
                    { id = "p_b", name = "beta", created_at = "2026-02-01" },
                },
                services = { {
                    service = {
                        id = "s_pg", status = "Running", updated_at = "",
                        spec = { project_id = "p_infra", name = "pg" },
                    },
                } },
                jobs = {},
            }
            require("infra/screen_stores").api.set {
                api_url = "https://exemplo.test:9797",
            }
            storage.set(%q, json.decode(%q))
            require("handlers/shell/desktop_layout").refresh()
        ]],
        CHAVE,
        json.encode(layout)
    ))
    return tela
end

local function atalhos(tela)
    return tela:eval([[
        local out = {}
        for _, item in require("infra/screen_stores").desktop.desktop_items do
            local lugar = if item.column
                then "@" .. item.column .. "," .. item.row
                else ""
            table.insert(out, (if item.is_widget
                then item.key
                else item.name) .. lugar)
        end
        return table.concat(out, " ")
    ]])
end

local function salvo(tela)
    return json.decode(
        tela:eval(string.format("return json.encode(storage.get(%q))", CHAVE))
    )
end

local ANTIGO = {
    pins = {
        { kind = "project", ref = "p_a" },
        { kind = "project", ref = "p_b" },
    },
    sort_mode = "free",
    positions = { ["project#3:p_a"] = 1, ["project#3:p_b"] = 10 },
}

--- o layout antigo vira células, sem perder atalho
function test_desktop__le_o_formato_antigo()
    local tela = nova(ANTIGO)
    assert_eq(
        atalhos(tela),
        "widget:server@8,1 widget:deploys@8,3 alfa@1,1 beta@2,2"
    )
end

--- soltar um atalho sobre outro o empurra, e tudo é gravado no formato novo
function test_desktop__arrastar_empurra_e_grava()
    local tela = nova(ANTIGO)
    tela:eval([[
        require("handlers/shell/desktop_layout").move_item {
            key = "project#3:p_b", column = 1, row = 1, columns = 11,
            order = {}, positions = {
                ["widget:server"] = { column = 8, row = 1 },
                ["widget:deploys"] = { column = 8, row = 3 },
                ["project#3:p_a"] = { column = 1, row = 1 },
                ["project#3:p_b"] = { column = 2, row = 2 },
            },
        }
    ]])
    assert_eq(
        atalhos(tela),
        "widget:server@8,1 widget:deploys@8,3 alfa@2,1 beta@1,1"
    )
    local layout = salvo(tela)
    assert_eq(layout.version, 1)
    assert_eq(#layout.pins, 2)
    assert_eq(layout.positions["project#3:p_b"].column, 1)
end

--- arrastar um widget empurra os atalhos da frente
function test_desktop__widget_empurra_atalhos()
    local tela = nova(ANTIGO)
    tela:eval([[
        require("handlers/shell/desktop_layout").move_item {
            key = "widget:server", column = 1, row = 1, columns = 11,
            order = {}, positions = {
                ["widget:server"] = { column = 8, row = 1 },
                ["widget:deploys"] = { column = 8, row = 3 },
                ["project#3:p_a"] = { column = 1, row = 1 },
                ["project#3:p_b"] = { column = 2, row = 2 },
            },
        }
    ]])
    assert_eq(
        atalhos(tela),
        "widget:server@1,1 widget:deploys@8,3 alfa@5,1 beta@5,2"
    )
end

--- por nome, os atalhos fluem; a posição guardada volta na ordem livre
function test_desktop__ordem_por_nome_preserva_as_celulas()
    local tela = nova(ANTIGO)
    tela:eval([[
        require("handlers/shell/desktop_layout").set_sort("modified")
    ]])
    assert_eq(atalhos(tela), "widget:server@8,1 widget:deploys@8,3 beta alfa")
    tela:eval([[
        require("handlers/shell/desktop_layout").set_sort("free")
    ]])
    assert_eq(
        atalhos(tela),
        "widget:server@8,1 widget:deploys@8,3 alfa@1,1 beta@2,2"
    )
end

--- um item da Infra fixado não some por a lista da Infra não ter chegado, e
--- um projeto excluído sai de vez
function test_desktop__o_que_fica_fixado()
    local tela = nova({
        pins = {
            { kind = "infra_item", ref = "s_pg" },
            { kind = "project", ref = "p_sumiu" },
        },
        sort_mode = "free",
        positions = {},
    })
    assert_eq(atalhos(tela), "widget:server@8,1 widget:deploys@8,3 pg")
    assert_eq(#salvo(tela).pins, 1)
end

--- esconder um widget tira da grade e guarda a escolha
function test_desktop__esconder_widget()
    local tela = nova(ANTIGO)
    tela:eval([[
        require("handlers/shell/desktop_layout").set_widget("server", false)
    ]])
    assert_eq(atalhos(tela), "widget:deploys@8,3 alfa@1,1 beta@2,2")
    assert_false(salvo(tela).widgets.server)
end

--- "mover para a direita" troca uma célula
function test_desktop__mover_pelo_menu()
    local tela = nova(ANTIGO)
    tela:eval([[
        require("handlers/shell/desktop_layout").move("project", "p_a", 1)
    ]])
    assert_eq(
        atalhos(tela),
        "widget:server@8,1 widget:deploys@8,3 alfa@2,1 beta@2,2"
    )
end
