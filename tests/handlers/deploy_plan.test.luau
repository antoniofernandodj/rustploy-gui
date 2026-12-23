--!nonstrict
-- "Deploy com dependências": start_deploy pede o plano ao daemon, mostra a
-- ordem num `dialog` declarado (app.gv) e decide pelo valor que `open_dialog`
-- devolve ("aceitar" | "so" | nil). O `State.api` é um falso injetado na VM da
-- tela com `tela:eval` (cada `component()` tem a sua VM: um
-- `require("infra/state")` daqui devolveria outra tabela). Ele registra os
-- comandos enviados ao daemon.
--
-- `open_dialog` suspende: o handler PARA nele, e `tela:answer(valor)` o retoma
-- com o valor que o clique num `choice` devolveria ("aceitar" | "so") ou nil
-- (Rejeitar / fundo). O contrato do próprio `open_dialog`/`choice` (qual botão
-- produz qual valor) é testado no glacier-ui.

local component = require("stores_de_tela").wrap(component)
local function nova()
    local tela = component("views/app.gv", {})
    tela:call("init")
    return tela
end

-- Injeta o api falso. `respostas` é código Luau de uma tabela { Comando =
-- resposta }.
local function com_api(tela, respostas)
    tela:eval([[
        local State = require("infra/state")
        local respostas = ]] .. respostas .. [[

        State.enviados = {}
        State.last_pairs = {}
        State.api = {
            rpc_checked = function(_self, comando)
                local nome = next(comando)
                table.insert(State.enviados, nome)
                local r = respostas[nome]
                if r == nil then
                    return false, "sem resposta no teste"
                end
                return true, r
            end,
        }
    ]])
end

-- Os comandos enviados ao daemon, na ordem, separados por vírgula.
local function enviados(tela)
    return tela:eval([[
        return table.concat(require("infra/state").enviados, ",")
    ]])
end

local PLANO_3 = [[{
    DeployWithDependenciesPlan = { DeployBatch = {
        { service_id = "db", service_name = "db", status = "Queued" },
        { service_id = "api", service_name = "api", status = "Queued" },
        { service_id = "wk", service_name = "worker", status = "Queued" },
    } },
}]]

-- As linhas do diálogo, "ordem. nome" (+ "*" nas que não dá para pular).
local function linhas(tela)
    return tela:eval([[
        local Stores = require("infra/screen_stores")
        local rows = Stores.deploy_plan.deploy_plan_rows
        local out = {}
        for _, row in ipairs(rows) do
            table.insert(out, row.label .. (if row.can_skip then "" else "*"))
        end
        return table.concat(out, "\n")
    ]])
end

-- Marca "Pular" nas linhas dadas, como a caixa da tela faz.
local function pular(tela, ids)
    tela:eval([[
        local Stores = require("infra/screen_stores")
        local rows = json.decode(json.encode(
            Stores.deploy_plan.deploy_plan_rows
        ))
        for _, row in ipairs(rows) do
            row.is_skipped = string.find("]] .. ids .. [[", row.id, 1, true)
                ~= nil
        end
        Stores.deploy_plan.set { deploy_plan_rows = json.array(rows) }
    ]])
end

--- sem conexão, pedir o deploy não prepara dialog nenhum (nem toast)
function test_deploy_plan__sem_conexao_o_deploy_e_inerte()
    local tela = nova()
    tela:eval([[
        require("handlers/services/detail/lifecycle").start_deploy("svc_1")
    ]])
    tela:eval([[
        require("handlers/services/detail/lifecycle").start_deploy(
            require("infra/screen_stores").selection_service.selected_service
        )
    ]])
    assert_nil(tela:get("__dialog.message"))
    assert_eq(#tela:toasts(), 0)
end

--- com dependências: pede o plano, semeia a ordem no corpo e para no diálogo,
--- sem deployar nada
function test_deploy_plan__com_dependencias_semeia_o_plano_e_espera_a_escolha()
    local tela = nova()
    com_api(tela, PLANO_3)
    tela:eval([[
        require("handlers/services/detail/lifecycle").start_deploy("svc_1")
    ]])
    assert_eq(enviados(tela), "DeployWithDependenciesPlan")
    assert_eq(linhas(tela), "1. db\n2. api\n3. worker")
    assert_eq(#tela:toasts(), 0)
end

--- o plano marca ao lado do nome o que não entra na fila
function test_deploy_plan__ordem_indica_o_que_nao_entra_na_fila()
    local tela = nova()
    com_api(
        tela,
        [[{
        DeployWithDependenciesPlan = { DeployBatch = {
            { service_name = "db", status = "Running" },
            { service_name = "api", status = "Queued" },
        } },
    }]]
    )
    tela:eval([[
        require("handlers/services/detail/lifecycle").start_deploy("svc_1")
    ]])
    assert_eq(linhas(tela), "1. db (not queued)*\n2. api")
end

--- sem dependências (plano de um item só): o deploy simples de sempre, sem
--- abrir diálogo
function test_deploy_plan__sem_dependencias_vai_direto_ao_deploy_simples()
    local tela = nova()
    com_api(
        tela,
        [[{
        DeployWithDependenciesPlan = { DeployBatch = {
            { service_name = "api", status = "Queued" },
        } },
        DeployStart = { Deployment = { id = "d1", state = "Queued" } },
    }]]
    )
    tela:eval([[
        require("handlers/services/detail/lifecycle").start_deploy("svc_1")
    ]])
    assert_eq(enviados(tela), "DeployWithDependenciesPlan,DeployStart")
    assert_nil(tela:get("__dialog.message"))
    assert_eq(
        tela:eval([[
        return require("infra/state").deploy_track.service_id
    ]]),
        "svc_1"
    )
end

--- plano indisponível (erro do daemon): também cai no deploy simples
function test_deploy_plan__plano_com_erro_cai_no_deploy_simples()
    local tela = nova()
    com_api(
        tela,
        [[{ DeployStart = { Deployment = { id = "d1", state = "Queued" } } }]]
    )
    tela:eval([[
        require("handlers/services/detail/lifecycle").start_deploy("svc_1")
    ]])
    assert_eq(enviados(tela), "DeployWithDependenciesPlan,DeployStart")
    assert_nil(tela:get("__dialog.message"))
end

--- Aceitar: deploya com as dependências, na ordem mostrada, para o serviço
--- pedido
function test_deploy_plan__aceitar_deploya_com_dependencias()
    local tela = nova()
    com_api(
        tela,
        [[{
        DeployWithDependenciesPlan = { DeployBatch = {
            { service_name = "db", status = "Queued" },
            { service_name = "api", status = "Queued" },
        } },
        DeployWithDependencies = { DeployBatch = {
            { status = "Queued" },
            { status = "Queued" },
        } },
    }]]
    )
    tela:eval([[
        local State = require("infra/state")
        local api = State.api
        local original = api.rpc_checked
        api.rpc_checked = function(self, comando)
            local nome = next(comando)
            if nome == "DeployWithDependencies" then
                State.alvo = comando[nome].service_id
                State.pulou = tostring(comando[nome].skip_running)
            end
            return original(self, comando)
        end
    ]])
    tela:eval([[
        require("handlers/services/detail/lifecycle").start_deploy("svc_1")
    ]])
    assert_eq(enviados(tela), "DeployWithDependenciesPlan")
    tela:answer("aceitar")
    assert_eq(
        enviados(tela),
        "DeployWithDependenciesPlan,DeployWithDependencies"
    )
    assert_eq(tela:eval([[ return require("infra/state").alvo ]]), "svc_1")
    assert_eq(tela:eval([[ return require("infra/state").pulou ]]), "false")
    assert_eq(#tela:toasts(), 1) -- "Deploy na fila: 2"
end

--- Só o serviço: o deploy simples do serviço pedido, sem o lote
function test_deploy_plan__so_o_servico_faz_o_deploy_simples()
    local tela = nova()
    com_api(
        tela,
        [[{
        DeployWithDependenciesPlan = { DeployBatch = {
            { service_name = "db", status = "Queued" },
            { service_name = "api", status = "Queued" },
        } },
        DeployStart = { Deployment = { id = "d1", state = "Queued" } },
    }]]
    )
    tela:eval([[
        require("handlers/services/detail/lifecycle").start_deploy("svc_1")
    ]])
    tela:answer("so")
    assert_eq(enviados(tela), "DeployWithDependenciesPlan,DeployStart")
    assert_eq(
        tela:eval([[
        return require("infra/state").deploy_track.service_id
    ]]),
        "svc_1"
    )
end

-- O daemon do teste: `sabe_pular` = devolve os marcados fora da fila.
local function daemon_que_pula(tela, sabe_pular)
    com_api(tela, PLANO_3)
    tela:eval([[
        local State = require("infra/state")
        local original = State.api.rpc_checked
        State.api.rpc_checked = function(self, comando)
            local nome = next(comando)
            local pedido = comando[nome]
            State.skip = table.concat(pedido.skip or {}, ",")
            local ok, resposta = original(self, comando)
            if nome == "DeployWithDependencies" then
                return true, { DeployBatch = { { status = "Queued" } } }
            end
            local sabe_pular = ]] .. tostring(sabe_pular) .. [[

            if sabe_pular and #(pedido.skip or {}) > 0 then
                local lote = json.decode(json.encode(resposta.DeployBatch))
                for _, item in ipairs(lote) do
                    if table.find(pedido.skip, item.service_id) then
                        item.status = "Skipped"
                    end
                end
                return true, { DeployBatch = lote }
            end
            return ok, resposta
        end
    ]])
    tela:eval([[
        require("handlers/services/detail/lifecycle").start_deploy("wk")
    ]])
end

--- marcar "Pular" manda os marcados em `skip` no deploy
function test_deploy_plan__pular_manda_os_marcados()
    local tela = nova()
    daemon_que_pula(tela, true)
    pular(tela, "db")
    tela:answer("aceitar")
    assert_eq(
        enviados(tela),
        "DeployWithDependenciesPlan,DeployWithDependenciesPlan,"
            .. "DeployWithDependencies"
    )
    assert_eq(tela:eval([[ return require("infra/state").skip ]]), "db")
end

--- um daemon antigo ignora `skip`: avisa e não faz deploy de nada
function test_deploy_plan__daemon_antigo_nao_deploya_o_que_se_mandou_pular()
    local tela = nova()
    daemon_que_pula(tela, false)
    pular(tela, "db")
    tela:answer("aceitar")
    assert_eq(
        enviados(tela),
        "DeployWithDependenciesPlan,DeployWithDependenciesPlan"
    )
    assert_has(tela:toasts()[1].message, "cannot skip services yet")
end

--- pular todos não manda nada
function test_deploy_plan__pular_todos_nao_deploya()
    local tela = nova()
    daemon_que_pula(tela, true)
    pular(tela, "db,api,wk")
    tela:answer("aceitar")
    assert_eq(enviados(tela), "DeployWithDependenciesPlan")
    assert_has(tela:toasts()[1].message, "every service was skipped")
end

--- Rejeitar (ou fechar o diálogo): nada mais é enviado ao daemon, nem toast
function test_deploy_plan__rejeitar_nao_deploya_nada()
    local tela = nova()
    com_api(tela, PLANO_3)
    tela:eval([[
        require("handlers/services/detail/lifecycle").start_deploy("svc_1")
    ]])
    tela:answer(nil)
    assert_eq(enviados(tela), "DeployWithDependenciesPlan")
    assert_eq(#tela:toasts(), 0)
end

--- sem diálogo aberto não há o que responder
function test_deploy_plan__sem_dialogo_pendente_answer_lanca()
    local tela = nova()
    assert_fails(function()
        tela:answer("aceitar")
    end, "nenhum diálogo pendente")
end
