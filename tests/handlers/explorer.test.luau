--!nonstrict
-- O menu de botão direito da lista do Explorador (docs/plano-explorador.md,
-- etapa 2): cada entrada chega ao mesmo comando do daemon que o botão
-- equivalente das telas de projeto, serviço e job manda, com as mesmas
-- confirmações.

local component = require("stores_de_tela").wrap(component)

local PROJETO = "p:p_loja"
local SERVICO = "p:p_loja/s:s_api"
local JOB = "p:p_loja/j:j_limpeza"

local function nova()
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:eval([[
        local State = require("infra/state")
        State.enviados = {}
        State.snap = {
            projects = { { id = "p_loja", name = "loja" } },
            services = {
                {
                    project_name = "loja",
                    service = {
                        id = "s_api",
                        status = "Running",
                        spec = { name = "api", project_id = "p_loja" },
                    },
                },
            },
            jobs = {
                {
                    project_name = "loja",
                    job = {
                        id = "j_limpeza",
                        name = "limpeza",
                        project_id = "p_loja",
                        enabled = true,
                    },
                },
            },
        }
        State.jobs_by_id = {
            j_limpeza = { id = "j_limpeza", name = "limpeza" },
        }
        State.api = {
            fetch = require("infra/net/api").fetch,
            rpc_checked = function(_self, comando)
                table.insert(State.enviados, (next(comando)))
                return true, {}
            end,
            rpc = function() return false, "sem daemon no teste" end,
        }
        require("handlers/shell/explorer").publish()
    ]])
    return tela
end

local function menu(tela, acao, caminho)
    tela:eval(
        string.format(
            [[ require("handlers/shell/explorer").menu(%q, %q) ]],
            acao,
            caminho
        )
    )
end

local function enviados(tela)
    return tela:eval([[
        return table.concat(require("infra/state").enviados, ",")
    ]])
end

--- Reiniciar manda ServiceReload sem perguntar
function test_menu__reiniciar_servico()
    local tela = nova()
    menu(tela, "reload", SERVICO)
    assert_eq(enviados(tela), "ServiceReload")
end

--- Parar pergunta antes; cancelar não manda nada
function test_menu__parar_cancelado()
    local tela = nova()
    menu(tela, "stop", SERVICO)
    tela:answer(false)
    assert_eq(enviados(tela), "")
end

--- Parar confirmado manda ServiceStop
function test_menu__parar_confirmado()
    local tela = nova()
    menu(tela, "stop", SERVICO)
    tela:answer(true)
    assert_eq(enviados(tela), "ServiceStop")
end

--- Parar e remover: para, pergunta pelos volumes e remove
function test_menu__remover_servico()
    local tela = nova()
    menu(tela, "delete_service", SERVICO)
    tela:answer(true)
    tela:answer(false)
    assert_eq(enviados(tela), "ServiceStop,ServiceDelete")
end

--- Deploy de tudo começa pelo plano do projeto
function test_menu__deploy_do_projeto_pede_o_plano()
    local tela = nova()
    menu(tela, "deploy_all", PROJETO)
    assert_eq(enviados(tela), "ProjectDeployPlan")
end

--- Excluir job pergunta antes, como na tela de jobs
function test_menu__excluir_job()
    local tela = nova()
    menu(tela, "delete_job", JOB)
    tela:answer(true)
    assert_eq(enviados(tela), "JobDelete")
end

--- "Abrir" numa pasta entra nela, sem sair do Explorador
function test_menu__abrir_pasta_entra_nela()
    local tela = nova()
    menu(tela, "open", PROJETO)
    assert_eq(tela:get("store.explorer.explorer_selected"), PROJETO)
    assert_eq(tela:get("store.explorer.explorer_title"), "loja")
end

--- um caminho que não existe mais (o item sumiu) não faz nada
function test_menu__caminho_inexistente()
    local tela = nova()
    menu(tela, "stop", "p:p_loja/s:sumiu")
    assert_eq(enviados(tela), "")
end
