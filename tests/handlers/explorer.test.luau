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

local function chama(tela, codigo)
    tela:eval("local E = require('handlers/shell/explorer') " .. codigo)
end

-- Um campo do store do Explorador, com o tipo de verdade.
local function campo(tela, nome)
    return tela:eval("return require('infra/screen_stores').explorer." .. nome)
end

--- sem pasta escolhida, a lista mostra a raiz (projetos, Infra, sistema)
function test_explorador__raiz_na_lista()
    local tela = nova()
    assert_eq(campo(tela, "explorer_title"), "Rustploy")
    assert_eq(campo(tela, "explorer_rows[1].id"), PROJETO)
    assert_eq(campo(tela, "explorer_rows[1].name"), "loja")
end

--- o primeiro clique num ícone escolhe; o segundo, numa pasta, entra nela
function test_explorador__clique_de_novo_abre()
    local tela = nova()
    chama(tela, string.format("E.tile(%q)", PROJETO))
    assert_eq(campo(tela, "explorer_row"), PROJETO)
    assert_eq(campo(tela, "explorer_selected"), "")
    chama(tela, string.format("E.tile(%q)", PROJETO))
    assert_eq(campo(tela, "explorer_selected"), PROJETO)
    assert_eq(campo(tela, "explorer_summary"), "Origin project · 2 item(s)")
end

--- subir uma pasta volta à raiz, com a pasta de onde se veio escolhida
function test_explorador__subir()
    local tela = nova()
    chama(tela, string.format("E.select(%q)", SERVICO))
    assert_true(campo(tela, "explorer_can_up"))
    chama(tela, "E.up()")
    assert_eq(campo(tela, "explorer_selected"), "")
    assert_eq(campo(tela, "explorer_row"), PROJETO)
    assert_false(campo(tela, "explorer_can_up"))
end

--- a barra de status e os botões do topo seguem o item escolhido
function test_explorador__barra_do_item_escolhido()
    local tela = nova()
    chama(tela, string.format("E.select(%q)", SERVICO))
    assert_true(campo(tela, "explorer_can_logs"))
    assert_eq(campo(tela, "explorer_deploy_action"), "deploy")
    assert_eq(campo(tela, "explorer_status_tone"), "ok")
    local status = campo(tela, "explorer_status")
    assert_eq(string.sub(status, 1, 3), "api")
    chama(tela, string.format("E.select(%q)", PROJETO))
    assert_false(campo(tela, "explorer_can_logs"))
    chama(tela, "E.bar('deploy_all')")
    assert_eq(enviados(tela), "ProjectDeployPlan")
end

--- a vista só aceita os três modos
function test_explorador__modo_da_vista()
    local tela = nova()
    assert_eq(campo(tela, "explorer_mode"), "icons")
    chama(tela, "E.set_mode('details')")
    assert_eq(campo(tela, "explorer_mode"), "details")
    chama(tela, "E.set_mode('xyz')")
    assert_eq(campo(tela, "explorer_mode"), "details")
end
