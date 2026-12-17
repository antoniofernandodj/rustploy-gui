--!nonstrict
-- "Fixar na área de trabalho" a partir do Explorador aberto como mini-app: o
-- storage do glacier é um arquivo POR JANELA, então o pin só chega à janela
-- principal pelo broadcast `desktop_layout_changed` (Layout.receive).
local component = require("stores_de_tela").wrap(component)

local SERVIDOR = "https://exemplo.test:9797"
local CHAVE = "desktop_layout:https___exemplo.test_9797"

local SEMEAR = [[
    local State = require("infra/state")
    State.snap = {
        projects = {
            {
                id = "p_loja",
                name = "loja",
                created_at = "2026-01-01T00:00:00Z",
            },
        },
        services = {
            {
                service = {
                    id = "s_api",
                    name = "api",
                    status = "running",
                    spec = { project_id = "p_loja", name = "api" },
                },
            },
        },
        jobs = {},
    }
    State.jobs_by_id = {}
    State.api = {
        fetch = require("infra/net/api").fetch,
        rpc_checked = function() return true, {} end,
        rpc = function() return false, "sem daemon no teste" end,
    }
    local Stores = require("infra/screen_stores")
    Stores.api.set { api_url = "]] .. SERVIDOR .. [[" }
    Stores.credential.set { api_token = "token" }
    require("handlers/shell/explorer").publish()
]]

local function principal()
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:eval(SEMEAR)
    return tela
end

local function explorador()
    local tela = component(
        "views/mini_app_window/apps/explorer.component.gv",
        {}
    )
    tela:eval(SEMEAR)
    return tela
end

local function layout_da(tela)
    return tela:eval([[
        return json.encode(storage.get("]] .. CHAVE .. [[") or {})
    ]])
end

local function primeiro_slot(tela)
    return tela:eval([[
        local Stores = require("infra/screen_stores")
        local atalhos = Stores.desktop.desktop_shortcuts or {}
        if type(atalhos) ~= "table" or #atalhos == 0 then
            return "sem-slots"
        end
        local primeiro = atalhos[1]
        return tostring(primeiro.has_item) .. ":" .. primeiro.name
    ]])
end

function test_pin__do_mini_app_o_layout_fica_no_storage_da_janela()
    local janela = explorador()
    janela:eval([[
        local Explorer = require("handlers/shell/explorer")
        Explorer.menu("pin_desktop", "projects/p:p_loja")
    ]])
    local layout = json.decode(layout_da(janela))
    assert_eq(#layout.pins, 1)
    assert_eq(layout.pins[1].kind, "project")
    assert_eq(layout.pins[1].ref, "p_loja")
end

function test_pin__o_broadcast_leva_o_pin_a_janela_principal()
    local janela = explorador()
    janela:eval([[
        local Explorer = require("handlers/shell/explorer")
        Explorer.menu("pin_desktop", "projects/p:p_loja")
    ]])
    local payload = json.encode({
        server = SERVIDOR,
        layout = json.decode(layout_da(janela)),
    })
    local tela = principal()
    tela:eval(
        "on_broadcast('desktop_layout_changed', json.decode([==["
            .. payload
            .. "]==]))"
    )
    assert_eq(primeiro_slot(tela), "true:loja")
    local layout = json.decode(layout_da(tela))
    assert_eq(#layout.pins, 1)
end
