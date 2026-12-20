--!nonstrict
-- "Fixar na área de trabalho" (menu de contexto do Explorador → desktop):
-- o pin grava no storage do cliente e o refresh publica os itens que a grade
-- da área de trabalho desenha.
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

--- Os atalhos publicados, sem os widgets: "loja,api".
local function atalhos(tela)
    return tela:eval([[
        local Stores = require("infra/screen_stores")
        local nomes = {}
        for _, item in ipairs(Stores.desktop.desktop_items) do
            if not item.is_widget then
                table.insert(nomes, item.name)
            end
        end
        return table.concat(nomes, ",")
    ]])
end

function test_pin__fixar_projeto_cria_o_primeiro_atalho()
    local tela = nova()
    tela:eval([[
        local Explorer = require("handlers/shell/explorer")
        Explorer.menu("pin_desktop", "projects/p:p_loja")
    ]])
    assert_eq(atalhos(tela), "loja")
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
    assert_eq(atalhos(tela), "loja")
end
