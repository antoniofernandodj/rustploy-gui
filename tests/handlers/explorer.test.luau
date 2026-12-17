--!nonstrict
-- O menu de botão direito da lista do Explorador (docs/plano-explorador.md,
-- etapa 2): cada entrada chega ao mesmo comando do daemon que o botão
-- equivalente das telas de projeto, serviço e job manda, com as mesmas
-- confirmações.

local component = require("stores_de_tela").wrap(component)

local PROJETO = "projects/p:p_loja"
local SERVICO = "projects/p:p_loja/s:s_api"
local JOB = "projects/p:p_loja/j:j_limpeza"

local function nova()
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:set("screen", "shell")
    tela:set("view", "explorer")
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
                        spec = {
                            name = "api",
                            project_id = "p_loja",
                            source = { Registry = { image = "nginx" } },
                        },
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
    menu(tela, "stop", "projects/p:p_loja/s:sumiu")
    assert_eq(enviados(tela), "")
end

local function chama(tela, codigo)
    tela:eval("local E = require('handlers/shell/explorer') " .. codigo)
end

-- Um campo do store do Explorador, com o tipo de verdade.
local function campo(tela, nome)
    return tela:eval("return require('infra/screen_stores').explorer." .. nome)
end

--- na raiz, a lista mostra Projetos e a Infra
function test_explorador__raiz_na_lista()
    local tela = nova()
    assert_eq(campo(tela, "explorer_title"), "Rustploy")
    assert_eq(campo(tela, "explorer_rows[1].id"), "projects")
end

--- o primeiro clique no ícone escolhe; o segundo, numa pasta, entra nela
function test_explorador__clique_de_novo_abre()
    local tela = nova()
    chama(tela, "E.navigate(\"projects\")")
    assert_eq(campo(tela, "explorer_new_action"), "new_project")
    chama(tela, string.format("E.tile(%q)", PROJETO))
    assert_eq(campo(tela, "explorer_row"), PROJETO)
    assert_eq(campo(tela, "explorer_selected"), "projects")
    chama(tela, string.format("E.tile(%q)", PROJETO))
    assert_eq(campo(tela, "explorer_selected"), PROJETO)
    assert_eq(campo(tela, "explorer_summary"), "Origin project · 2 item(s)")
    assert_eq(campo(tela, "explorer_new_action"), "new_service")
end

--- abrir um serviço ou um job troca o painel, sem sair do Explorador
function test_explorador__abre_servico_e_job()
    local tela = nova()
    menu(tela, "open", SERVICO)
    assert_eq(campo(tela, "explorer_content"), "service")
    assert_eq(tela:get("view"), "explorer")
    assert_eq(tela:get("selected_service"), "s_api")
    menu(tela, "open", JOB)
    assert_eq(campo(tela, "explorer_content"), "job")
    assert_eq(tela:get("selected_job"), "j_limpeza")
    chama(tela, "E.up()")
    assert_eq(campo(tela, "explorer_content"), "folder")
    assert_eq(campo(tela, "explorer_row"), JOB)
end

--- voltar e avançar percorrem os lugares da aba
function test_explorador__voltar_e_avancar()
    local tela = nova()
    assert_false(campo(tela, "explorer_can_back"))
    chama(tela, "E.navigate(\"projects\")")
    chama(tela, string.format("E.navigate(%q)", PROJETO))
    tela:call("on_back")
    assert_eq(campo(tela, "explorer_selected"), "projects")
    assert_true(campo(tela, "explorer_can_forward"))
    chama(tela, "E.forward()")
    assert_eq(campo(tela, "explorer_selected"), PROJETO)
    assert_false(campo(tela, "explorer_can_forward"))
end

--- o endereço digitado leva ao item; um que não existe deixa tudo como está
function test_explorador__barra_de_endereco()
    local tela = nova()
    chama(tela, "E.edit_address()")
    assert_true(campo(tela, "explorer_address_editing"))
    chama(tela, "E.type_address(\"rp://loja/api\") E.go_to_address()")
    assert_eq(campo(tela, "explorer_selected"), SERVICO)
    assert_false(campo(tela, "explorer_address_editing"))
    chama(
        tela,
        "E.edit_address() E.type_address('rp://x') E.go_to_address()"
    )
    assert_eq(campo(tela, "explorer_selected"), SERVICO)
end

--- cada aba tem lugar, vista e histórico próprios
function test_explorador__abas_independentes()
    local tela = nova()
    chama(
        tela,
        string.format("E.navigate(%q) E.set_mode('details')", PROJETO)
    )
    chama(tela, "E.new_tab(\"projects\") E.set_mode(\"large\")")
    assert_eq(campo(tela, "explorer_tabs[2].active"), true)
    assert_eq(campo(tela, "explorer_selected"), "projects")
    assert_false(campo(tela, "explorer_can_back"))
    local primeira = campo(tela, "explorer_tabs[1].id")
    chama(tela, string.format("E.switch_tab(%q)", primeira))
    assert_eq(campo(tela, "explorer_selected"), PROJETO)
    assert_eq(campo(tela, "explorer_mode"), "details")
    chama(tela, string.format("E.close_tab(%q)", primeira))
    assert_eq(campo(tela, "explorer_selected"), "projects")
    assert_eq(campo(tela, "explorer_mode"), "large")
end

--- fechar a última aba fecha a janela do Explorador, mas não a principal
function test_explorador__fechar_a_ultima_aba_fecha_a_janela()
    local tela = nova()
    local seen = tela:eval([[
        local Stores = require("infra/screen_stores")
        local Explorer = require("handlers/shell/explorer")
        local closed = 0
        local old_close = close_window
        close_window = function()
            closed += 1
        end
        Explorer.close_tab("")
        local on_main = closed
        Stores.desktop_window.set("desktop_window_id", "explorer#1")
        Explorer.close_tab("")
        close_window = old_close
        return on_main .. "|" .. closed
    ]])
    assert_eq(seen, "0|1")
end

--- segundo clique no nome renomeia; desfazer volta o nome
function test_explorador__renomear_e_desfazer()
    local tela = nova()
    chama(
        tela,
        string.format("E.navigate('projects') E.name_click(%q)", PROJETO)
    )
    assert_eq(campo(tela, "explorer_renaming"), "")
    chama(tela, string.format("E.name_click(%q)", PROJETO))
    assert_eq(campo(tela, "explorer_renaming"), PROJETO)
    tela:eval([[
        local Edit = require("handlers/shell/explorer_edit")
        Edit.type_name("loja-nova")
        Edit.commit_rename()
    ]])
    assert_eq(enviados(tela), "ProjectUpdate")
    assert_true(campo(tela, "explorer_can_undo"))
    menu(tela, "undo", "")
    assert_eq(enviados(tela), "ProjectUpdate,ProjectUpdate")
    assert_true(campo(tela, "explorer_can_redo"))
end

--- um projeto com serviço ou job dentro não chega a pedir a exclusão
function test_menu__projeto_com_servico_nao_e_excluido()
    local tela = nova()
    menu(tela, "delete_project", PROJETO)
    assert_eq(enviados(tela), "")
end

--- copiar e colar um job cria outro no projeto, com nome livre
function test_menu__copiar_e_colar_job()
    local tela = nova()
    menu(tela, "copy", JOB)
    menu(tela, "paste", PROJETO)
    assert_eq(enviados(tela), "JobCreate")
end

local function escolhidos(tela)
    return tela:eval([[
        return #require("infra/screen_stores").explorer.explorer_selection
    ]])
end

--- selecionar todos e inverter
function test_explorador__selecao()
    local tela = nova()
    chama(tela, string.format("E.navigate(%q) E.select_all()", PROJETO))
    assert_eq(escolhidos(tela), 2)
    chama(tela, "E.invert_selection()")
    assert_eq(escolhidos(tela), 0)
end

--- os botões do topo seguem o item escolhido: logs e deploy num serviço,
--- deploy de tudo num projeto, nada numa pasta do sistema
function test_explorador__barra_do_item_escolhido()
    local tela = nova()
    chama(tela, string.format("E.select(%q)", SERVICO))
    assert_eq(campo(tela, "explorer_content"), "folder")
    assert_true(campo(tela, "explorer_can_logs"))
    assert_eq(campo(tela, "explorer_deploy_action"), "deploy")
    assert_eq(campo(tela, "explorer_status_tone"), "ok")
    assert_eq(string.sub(campo(tela, "explorer_status"), 1, 3), "api")
    chama(tela, string.format("E.select(%q)", PROJETO))
    assert_false(campo(tela, "explorer_can_logs"))
    assert_eq(campo(tela, "explorer_deploy_action"), "deploy_all")
    chama(tela, "E.select(\"projects\")")
    assert_eq(campo(tela, "explorer_deploy_action"), "")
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

--- aberto por um atalho da área de trabalho, o projeto não tem para onde
--- voltar, mas sobe até Projetos
function test_explorador__aberto_por_atalho_sobe_um_nivel()
    local tela = nova()
    tela:eval([[
        require("infra/screen_stores").explorer.set {
            explorer_target = "project|p_loja|",
        }
        require("handlers/shell/explorer").publish()
    ]])
    assert_eq(campo(tela, "explorer_selected"), PROJETO)
    assert_false(campo(tela, "explorer_can_back"))
    assert_true(campo(tela, "explorer_can_up"))
    chama(tela, "E.up()")
    assert_eq(campo(tela, "explorer_selected"), "projects")
    assert_eq(campo(tela, "explorer_row"), PROJETO)
end

-- ── Ordem dos serviços (gravada no servidor) ─────────────────────────────

-- Três serviços e um job; `recusa` faz o daemon negar a gravação.
local function com_tres_servicos(recusa)
    local tela = nova()
    tela:eval(string.format([[
        local State = require("infra/state")
        local function servico(id, nome)
            return {
                project_name = "loja",
                service = {
                    id = id,
                    status = "Running",
                    spec = {
                        name = nome,
                        project_id = "p_loja",
                        source = { Registry = { image = "nginx" } },
                    },
                },
            }
        end
        State.snap.services = {
            servico("s_worker", "worker"),
            servico("s_api", "api"),
            servico("s_db", "db"),
        }
        State.api = {
            fetch = require("infra/net/api").fetch,
            rpc_checked = function(_self, comando)
                local pedido = comando.ProjectServicesReorder
                if pedido then
                    State.ordem = table.concat(pedido.service_ids, ",")
                    if %s then
                        return false, "recusado"
                    end
                end
                return true, {}
            end,
            rpc = function() return false, "sem daemon no teste" end,
        }
        require("handlers/shell/explorer").publish()
        require("handlers/shell/explorer").navigate("projects/p:p_loja")
        require("handlers/shell/explorer").set_sort("free")
    ]], tostring(recusa == true)))
    return tela
end

local function nomes(tela)
    return tela:eval([[
        local nomes = {}
        local linhas = require("infra/screen_stores").explorer.explorer_rows
        for _, linha in linhas do
            table.insert(nomes, linha.name)
        end
        return table.concat(nomes, ",")
    ]])
end

local function ordem_enviada(tela)
    return tela:eval([[ return require("infra/state").ordem ]])
end

--- na ordem livre, os serviços seguem o servidor e vêm antes do resto
function test_ordem__livre_segue_o_servidor()
    local tela = com_tres_servicos()
    assert_eq(nomes(tela), "worker,api,db,limpeza")
end

--- mover um serviço manda a ordem inteira do projeto
function test_ordem__mover_servico_grava_no_servidor()
    local tela = com_tres_servicos()
    menu(tela, "move_up", "projects/p:p_loja/s:s_db")
    assert_eq(ordem_enviada(tela), "s_worker,s_db,s_api")
end

--- na ponta da lista não há o que gravar
function test_ordem__na_ponta_nao_grava()
    local tela = com_tres_servicos()
    menu(tela, "move_up", "projects/p:p_loja/s:s_worker")
    assert_nil(ordem_enviada(tela))
end

--- se o servidor recusa, a linha fica onde estava
function test_ordem__recusa_mantem_a_ordem()
    local tela = com_tres_servicos(true)
    menu(tela, "move_down", "projects/p:p_loja/s:s_worker")
    assert_eq(nomes(tela), "worker,api,db,limpeza")
end
