--!nonstrict
-- A seleção múltipla do Explorador: os gestos da `surface`, o menu do grupo e
-- o que cada ação manda ao daemon, com a confirmação e o resumo.

local component = require("stores_de_tela").wrap(component)

local PASTA = "projects/p:p_loja"
local API = PASTA .. "/s:s_api"
local DB = PASTA .. "/s:s_db"
local WORKER = PASTA .. "/s:s_worker"
local LIMPEZA = PASTA .. "/j:j_limpeza"
local COPIA = PASTA .. "/j:j_copia"

-- `recusa` é o id que o daemon falso recusa.
local function nova()
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:set("screen", "shell")
    tela:set("view", "explorer")
    tela:eval([[
        local State = require("infra/state")
        State.enviados = {}
        local function servico(id, nome)
            return {
                project_name = "loja",
                service = {
                    id = id,
                    status = "Running",
                    updated_at = "",
                    spec = {
                        name = nome,
                        project_id = "p_loja",
                        source = { Registry = { image = "nginx" } },
                    },
                },
            }
        end
        local function job(id, nome, enabled)
            return {
                id = id,
                name = nome,
                project_id = "p_loja",
                enabled = enabled,
            }
        end
        local limpeza = job("j_limpeza", "limpeza", true)
        local copia = job("j_copia", "copia", false)
        State.snap = {
            projects = { { id = "p_loja", name = "loja" } },
            services = {
                servico("s_api", "api"),
                servico("s_db", "db"),
                servico("s_worker", "worker"),
            },
            jobs = { { job = limpeza }, { job = copia } },
        }
        State.jobs_by_id = { j_limpeza = limpeza, j_copia = copia }
        local planos = {
            s_api = { { "s_db", "db", 0 }, { "s_api", "api", 1 } },
            s_worker = {
                { "s_fila", "fila", 0 },
                { "s_db", "db", 0 },
                { "s_worker", "worker", 1 },
            },
            s_db = { { "s_db", "db", 0 } },
        }
        local function lote(id)
            local itens = {}
            for _, passo in planos[id] do
                table.insert(itens, {
                    service_id = passo[1],
                    service_name = passo[2],
                    wave = passo[3],
                    status = if passo[1] == "s_fila"
                        then "Skipped"
                        else "Queued",
                })
            end
            return { DeployBatch = itens }
        end
        State.api = {
            fetch = require("infra/net/api").fetch,
            rpc_checked = function(_self, comando)
                local nome, campos = next(comando)
                local id = campos.service_id or campos.id
                table.insert(State.enviados, nome .. ":" .. tostring(id))
                if id == State.recusa then
                    return false, "recusado"
                end
                if nome == "DeployWithDependenciesPlan" then
                    return true, lote(id)
                elseif nome == "DeployWithDependencies" then
                    return true, lote(id)
                end
                return true, {}
            end,
            rpc = function() return false, "sem daemon no teste" end,
        }
        local Explorer = require("handlers/shell/explorer")
        Explorer.publish()
        Explorer.navigate("projects/p:p_loja")
        State.enviados = {}
    ]])
    return tela
end

local function chama(tela, codigo)
    return tela:eval("local E = require('handlers/shell/explorer') " .. codigo)
end

local function campo(tela, nome)
    return tela:eval("return require('infra/screen_stores').explorer." .. nome)
end

local function gesto(tela, fonte, caminhos, extras)
    local lista = {}
    for _, caminho in caminhos do
        table.insert(lista, string.format("%q", caminho))
    end
    chama(
        tela,
        string.format(
            [[
                local ordem = {}
                for _, linha in require("infra/screen_stores")
                    .explorer.explorer_rows
                do
                    table.insert(ordem, linha.id)
                end
                E.select_items({
                    source = %q, keys = { %s }, ctrl = %s, shift = %s,
                    order = ordem,
                })
            ]],
            fonte,
            table.concat(lista, ","),
            tostring(extras == "ctrl"),
            tostring(extras == "shift")
        )
    )
end

local function escolhidos(tela)
    return tela:eval([[
        local ids = {}
        for _, caminho in require("infra/screen_stores")
            .explorer.explorer_selection
        do
            table.insert(ids, (string.match(caminho, "[^:]+$")))
        end
        return table.concat(ids, ",")
    ]])
end

local function enviados(tela)
    return tela:eval([[
        return table.concat(require("infra/state").enviados, " ")
    ]])
end

local function acoes(tela)
    return tela:eval([[
        local ids = {}
        for _, acao in require("infra/screen_stores")
            .explorer.explorer_group_actions
        do
            table.insert(ids, acao.id)
        end
        return table.concat(ids, ",")
    ]])
end

--- Ctrl soma, Shift pega o intervalo, o vazio desfaz
function test_grupo__gestos()
    local tela = nova()
    gesto(tela, "click", { API })
    gesto(tela, "click", { WORKER }, "ctrl")
    assert_eq(escolhidos(tela), "s_api,s_worker")
    assert_eq(campo(tela, "explorer_status"), "2 items selected · services")
    gesto(tela, "click", { API })
    gesto(tela, "click", { DB }, "shift")
    -- por nome: api, copia, db
    assert_eq(escolhidos(tela), "s_api,j_copia,s_db")
    gesto(tela, "background", {})
    assert_eq(escolhidos(tela), "")
end

--- a `surface` escolhe no aperto: o clique que escolheu não abre, o próximo
--- abre
function test_grupo__o_clique_que_escolhe_nao_abre()
    local tela = nova()
    gesto(tela, "click", { API })
    chama(tela, string.format("E.tile(%q)", API))
    assert_eq(campo(tela, "explorer_content"), "folder")
    gesto(tela, "click", { API })
    chama(tela, string.format("E.tile(%q)", API))
    assert_eq(campo(tela, "explorer_content"), "service")
end

--- com vários escolhidos, clicar num deles volta a escolher só ele
function test_grupo__clique_num_dos_escolhidos()
    local tela = nova()
    gesto(tela, "rect", { API, DB })
    chama(tela, string.format("E.name_click(%q)", API))
    gesto(tela, "click", { API })
    assert_eq(escolhidos(tela), "s_api")
    assert_eq(campo(tela, "explorer_renaming"), "")
end

--- o menu do grupo só mostra o que vale para todos
function test_grupo__menu()
    local tela = nova()
    gesto(tela, "rect", { API, DB })
    assert_eq(
        acoes(tela),
        "deploy,reload,stop,copy,export,pin_desktop,delete_service"
    )
    assert_false(campo(tela, "explorer_group_is_mixed"))
    assert_eq(campo(tela, "explorer_deploy_label"), "Deploy (2)")
    gesto(tela, "rect", { API, LIMPEZA })
    assert_eq(acoes(tela), "copy,pin_desktop")
    assert_true(campo(tela, "explorer_group_is_mixed"))
    assert_eq(campo(tela, "explorer_deploy_action"), "")
    gesto(tela, "click", { API })
    assert_eq(acoes(tela), "")
end

--- toda ação de grupo tem quem a execute e um nome
function test_grupo__acoes_completas()
    local tela = nova()
    assert_eq(
        tela:eval([[
            local Selection = require("presentation/explorer_selection")
            local Group = require("handlers/shell/explorer_group")
            local faltam = {}
            for _, par in { { "service", "job" }, { "job", "job" },
                { "service", "service" } }
            do
                local itens = {}
                for i, tipo in par do
                    table.insert(itens, { kind = tipo, enabled = i == 1 })
                end
                for _, acao in Selection.actions(itens) do
                    if not Group.is_complete(acao.id) then
                        table.insert(faltam, acao.id)
                    end
                end
            end
            return table.concat(faltam, ",")
        ]]),
        ""
    )
end

--- parar vários pergunta uma vez e manda um comando por serviço; a falha de
--- um não impede os outros
function test_grupo__parar()
    local tela = nova()
    gesto(tela, "rect", { API, DB, WORKER })
    tela:eval([[ require("infra/state").recusa = "s_db" ]])
    chama(tela, "E.menu('stop', '')")
    assert_eq(enviados(tela), "")
    tela:answer(true)
    assert_eq(
        enviados(tela),
        "ServiceStop:s_api ServiceStop:s_db ServiceStop:s_worker"
    )
end

--- cancelar não manda nada
function test_grupo__parar_cancelado()
    local tela = nova()
    gesto(tela, "rect", { API, DB })
    chama(tela, "E.menu('stop', '')")
    tela:answer(false)
    assert_eq(enviados(tela), "")
end

--- excluir jobs: uma confirmação, um pedido por job
function test_grupo__excluir_jobs()
    local tela = nova()
    gesto(tela, "rect", { LIMPEZA, COPIA })
    chama(tela, "E.menu('delete_job', '')")
    tela:answer(true)
    -- na ordem em que a pasta mostra
    assert_eq(enviados(tela), "JobDelete:j_copia JobDelete:j_limpeza")
end

--- ativar só alcança o pausado
function test_grupo__ativar_jobs()
    local tela = nova()
    gesto(tela, "rect", { LIMPEZA, COPIA })
    chama(tela, "E.menu('enable_job', '')")
    assert_eq(enviados(tela), "JobUpdate:j_copia")
end

--- uma ação de um item só, com vários escolhidos, não faz nada
function test_grupo__acao_de_um_so()
    local tela = nova()
    gesto(tela, "rect", { API, DB })
    chama(tela, "E.menu('rename', '')")
    assert_eq(campo(tela, "explorer_renaming"), "")
    assert_false(campo(tela, "explorer_can_rename"))
    gesto(tela, "rect", { API, LIMPEZA })
    chama(tela, "E.menu('stop', '')")
    assert_eq(enviados(tela), "")
end

--- deploy de vários: soma os planos, sem repetir, e só enfileira os
--- escolhidos, na ordem
function test_grupo__deploy_soma_os_planos()
    local tela = nova()
    local passos = tela:eval([[
        local Group = require("handlers/shell/explorer_group")
        local function item(id, onda, status)
            return {
                service_id = id, service_name = id, wave = onda,
                status = status or "Queued",
            }
        end
        local passos = Group.merge_plans({
            { item("db", 0), item("api", 1) },
            { item("fila", 0, "Skipped"), item("db", 0), item("web", 1) },
        }, { api = true, web = true })
        local out = {}
        for _, passo in passos do
            table.insert(out, passo.name .. (if passo.chosen then "*" else ""))
        end
        return table.concat(out, ",")
    ]])
    assert_eq(passos, "db,api*,web*")
end

--- a grade guarda a célula pelo id, e arrastar passa à ordem livre
function test_grade__mover_grava_e_empurra()
    local tela = nova()
    chama(
        tela,
        string.format(
            [[
            E.move_item({
                key = %q, column = 1, row = 1, columns = 3,
                order = { %q, %q }, positions = {
                    [%q] = { column = 1, row = 1 },
                    [%q] = { column = 2, row = 1 },
                },
            })
        ]],
            DB,
            API,
            DB,
            API,
            DB
        )
    )
    assert_eq(campo(tela, "explorer_sort_mode"), "free")
    assert_eq(
        tela:eval([[
            local out = {}
            for _, linha in require("infra/screen_stores")
                .explorer.explorer_rows
            do
                if linha.column then
                    table.insert(
                        out,
                        linha.name .. linha.column .. linha.row
                    )
                end
            end
            table.sort(out)
            return table.concat(out, ",")
        ]]),
        "api21,db11"
    )
    -- em ordem de nome a célula não vale, mas continua guardada
    chama(tela, "E.set_sort('name')")
    assert_nil(campo(tela, "explorer_rows[1].column"))
    chama(tela, "E.set_sort('free')")
    assert_eq(campo(tela, "explorer_rows[1].column") ~= nil, true)
end
