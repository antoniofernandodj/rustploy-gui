--!nonstrict
-- Ambientes e jobs pelo menu do Explorador (docs/plano-paridade-desktop.md,
-- etapa 2): criar, levar uma versão entre os lados, comparar e destruir.

local component = require("stores_de_tela").wrap(component)

local ORIGEM = "projects/p:p_loja"
local AMBIENTE = "projects/p:p_loja/e:p_homolog"
local API_DO_AMBIENTE = "projects/p:p_loja/e:p_homolog/s:s_api_h"

-- `par` troca campos do único par que o daemon devolve na comparação.
local function nova(par)
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:set("screen", "shell")
    tela:set("view", "explorer")
    tela:eval([[
        local State = require("infra/state")
        State.enviados = {}
        State.snap = {
            projects = {
                { id = "p_loja", name = "loja" },
                {
                    id = "p_homolog",
                    name = "homolog",
                    environment = {
                        name = "homolog",
                        origin_project_id = "p_loja",
                    },
                },
            },
            services = {
                {
                    project_name = "homolog",
                    service = {
                        id = "s_api_h",
                        status = "Running",
                        spec = {
                            name = "api",
                            project_id = "p_homolog",
                            source = { Registry = { image = "nginx" } },
                        },
                    },
                },
            },
            jobs = {},
        }
        local par = {
            service_name = "api",
            origin_service_id = "s_api",
            environment_service_id = "s_api_h",
            origin_release_number = 3,
            environment_release_number = 4,
            can_promote_to_origin = true,
            can_bring_from_origin = true,
            same_image = false,
            changes = {},
        }
        for campo, valor in json.decode([==[]] .. json.encode(par or {
        _ = 0,
    }) .. [[]==]) do
            par[campo] = valor
        end
        State.api = {
            fetch = require("infra/net/api").fetch,
            rpc_checked = function(_self, comando)
                local nome = next(comando)
                table.insert(
                    State.enviados,
                    nome .. json.encode(comando[nome])
                )
                if nome == "EnvironmentCompare" then
                    return true, {
                        EnvironmentComparison = {
                            origin_project_name = "loja",
                            environment_name = "homolog",
                            services = { par },
                            project_env_changes = {},
                        },
                    }
                elseif nome == "EnvironmentCreate" then
                    return true, { Project = { id = "p_novo" } }
                end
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
        return table.concat(require("infra/state").enviados, ";")
    ]])
end

local function campo(tela, nome)
    return tela:eval("return require('infra/screen_stores')." .. nome)
end

--- o ambiente fica sob a origem, e os serviços dele sabem que estão nele
function test_ambiente__servico_sabe_que_esta_no_ambiente()
    local tela = nova()
    menu(tela, "open", AMBIENTE)
    assert_eq(campo(tela, "explorer.explorer_rows[1].id"), API_DO_AMBIENTE)
    assert_eq(campo(tela, "explorer.explorer_rows[1].in_environment"), true)
end

--- Novo ambiente usa o diálogo de nome e cria na origem
function test_ambiente__criar()
    local tela = nova()
    menu(tela, "new_environment", ORIGEM)
    assert_eq(campo(tela, "explorer.explorer_new_environment_of"), "p_loja")
    tela:eval([[
        require("infra/screen_stores").explorer.set {
            explorer_new_project_name = " teste ",
        }
        require("handlers/shell/explorer_actions").create_project()
    ]])
    local pedido = enviados(tela)
    assert(string.find(pedido, "EnvironmentCreate", 1, true))
    assert(string.find(pedido, '"name":"teste"', 1, true))
    assert_eq(campo(tela, "explorer.explorer_new_project"), false)
end

--- um ambiente não tem ambientes: a entrada só vale para a origem
function test_ambiente__nao_se_cria_dentro_de_outro()
    local tela = nova()
    menu(tela, "new_environment", AMBIENTE)
    assert_eq(campo(tela, "explorer.explorer_new_project"), false)
end

--- Promover compara, pergunta e leva do ambiente para a origem
function test_ambiente__promover_servico()
    local tela = nova()
    menu(tela, "promote", API_DO_AMBIENTE)
    tela:answer(true)
    local pedido = enviados(tela)
    assert(string.find(pedido, '"from_service_id":"s_api_h"', 1, true))
    assert(string.find(pedido, '"to_service_id":"s_api"', 1, true))
end

--- Trazer faz o caminho contrário
function test_ambiente__trazer_da_origem()
    local tela = nova()
    menu(tela, "bring", API_DO_AMBIENTE)
    tela:answer(true)
    assert(
        string.find(enviados(tela), '"from_service_id":"s_api"', 1, true)
    )
end

--- sem versão para levar, avisa e não manda nada
function test_ambiente__sem_versao_nao_promove()
    local tela = nova { can_promote_to_origin = false }
    menu(tela, "promote", API_DO_AMBIENTE)
    assert_nil(string.find(enviados(tela), "EnvironmentPromote", 1, true))
end

--- Destruir abre a confirmação que pede o nome
function test_ambiente__destruir_pede_o_nome()
    local tela = nova()
    menu(tela, "destroy_environment", AMBIENTE)
    assert_eq(
        campo(tela, "project_environments.environment_destroy_open"),
        true
    )
    assert_eq(
        campo(tela, "project_environments.environment_destroy_name"),
        "homolog"
    )
    assert_eq(enviados(tela), "")
end
