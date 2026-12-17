--!nonstrict
-- "Fixar na área de trabalho" (menu de contexto do Explorador → desktop):
-- o pin grava no storage do cliente e o refresh publica os slots que a
-- área de trabalho renderiza (slot 1 = o item fixado, resto são placeholders).
local component = require("stores_de_tela").wrap(component)

local PROJETO = "projects/p:p_loja"

local function nova()
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:eval([[
        local State = require("infra/state")
        State.snap = {
            projects = { { id = "p_loja", name = "loja" } },
            services = {}, jobs = {},
        }
        State.jobs_by_id = {}
        State.api = {
            fetch = require("infra/net/api").fetch,
            rpc_checked = function() return true, {} end,
            rpc = function() return false, "sem daemon no teste" end,
        }
        require("handlers/shell/explorer").publish()
    ]])
    return tela
end

--- O primeiro slot publicado (o item fixado, quando há).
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

function test_pin__fixar_projeto_cria_o_primeiro_atalho()
    local tela = nova()
    tela:eval([[
        local Explorer = require("handlers/shell/explorer")
        Explorer.menu("pin_desktop", "projects/p:p_loja")
    ]])
    assert_eq(primeiro_slot(tela), "true:loja")
end

--- Fixar o mesmo item de novo não duplica o atalho.
function test_pin__fixar_de_novo_nao_duplica()
    local tela = nova()
    tela:eval([[
        local Explorer = require("handlers/shell/explorer")
        Explorer.menu("pin_desktop", "projects/p:p_loja")
    ]])
    tela:eval([[
        local Explorer = require("handlers/shell/explorer")
        Explorer.menu("pin_desktop", "projects/p:p_loja")
    ]])
    assert_eq(primeiro_slot(tela), "true:loja")
    local total = tela:eval([[
        local Stores = require("infra/screen_stores")
        local vivos = 0
        for _, a in ipairs(Stores.desktop.desktop_shortcuts or {}) do
            if a.has_item then
                vivos += 1
            end
        end
        return tostring(vivos)
    ]])
    assert_eq(total, "1")
end
