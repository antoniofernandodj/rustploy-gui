--!nonstrict
-- A aba "Bancos compartilhados" do projeto pelo ViewModel
-- (views/shell/project_databases/project_databases.vm.luau): usar um banco
-- compartilhado, editar e remover. O `State.api` é um falso que registra o que
-- recebe.

local component = require("stores_de_tela").wrap(component)
local function tela_bancos()
    local tela = component("views/app.gv", { access_key = "x" })
    tela:call("init")
    for k, v in
        {
            screen = "shell",
            view = "project_services",
            project_loading = false,
            project_tab = "databases",
            selected_project_id = "prj_1",
            project_databases = json.encode({
                {
                    id = "mdb_1",
                    name = "rdo",
                    server = "pg",
                    env_var = "DATABASE_URL",
                    url = "postgres://x",
                    limit = "5",
                    timeout = "",
                },
            }),
            project_databases_count = 1,
            project_shared_servers = json.encode({
                { id = "svc_pg", name = "pg" },
            }),
            project_shared_servers_count = 1,
        }
    do
        tela:set(k, v)
    end
    tela:eval([[
        local State = require("infra/state")
        require("handlers/projects/project_databases").load = function() end
        State.enviados = {}
        State.api = {
            rpc_checked = function(_, command)
                table.insert(State.enviados, json.encode(command))
                return true, {}
            end,
        }
    ]])
    return tela
end

local function aba(tela)
    return tela:vm("ProjectDatabasesTab")
end

local function enviados(tela)
    return json.decode(tela:eval([[
        return json.encode(require("infra/state").enviados)
    ]]))
end

function test_usar_sem_servidor_ou_nome_avisa_e_nao_envia()
    local tela = tela_bancos()
    local vm = aba(tela)
    vm:call("use")
    assert_eq(#enviados(tela), 0)
    assert_eq(#tela:toasts(), 1)
end

function test_usar_envia_o_comando_com_o_projeto_e_limpa_o_formulario()
    local tela = tela_bancos()
    local vm = aba(tela)
    vm:set("server", "svc_pg")
    vm:set("name", " meu_db ")
    vm:set("limit", "10")
    vm:call("use")
    local comando = json.decode(enviados(tela)[1]).ManagedDatabaseCreate
    assert_eq(comando.server_service_id, "svc_pg")
    assert_eq(comando.project_id, "prj_1")
    assert_eq(comando.name, "meu_db")
    assert_eq(comando.connection_limit, 10)
    assert_nil(comando.statement_timeout_ms)
    assert_eq(vm:get("name"), "")
    assert_eq(vm:get("server"), "")
end

function test_editar_carrega_a_linha_e_cancelar_esvazia()
    local tela = tela_bancos()
    local vm = aba(tela)
    vm:call("edit", "mdb_1")
    assert_eq(vm:get("edit_id"), "mdb_1")
    assert_eq(vm:get("edit_env"), "DATABASE_URL")
    assert_eq(vm:get("edit_limit"), "5")
    vm:call("cancel_edit")
    assert_eq(vm:get("edit_id"), "")
end

function test_salvar_a_edicao_envia_so_o_que_a_linha_tem()
    local tela = tela_bancos()
    local vm = aba(tela)
    vm:call("edit", "mdb_1")
    vm:set("edit_env", "OUTRA")
    vm:set("edit_limit", "")
    vm:call("save_edit")
    local comando = json.decode(enviados(tela)[1]).ManagedDatabaseUpdate
    assert_eq(comando.id, "mdb_1")
    assert_eq(comando.env_var, "OUTRA")
    assert_nil(comando.connection_limit)
    assert_eq(vm:get("edit_id"), "")
end

function test_mostrar_a_url_e_remover_confirma_antes()
    local tela = tela_bancos()
    local vm = aba(tela)
    vm:call("show", "mdb_1")
    assert_eq(vm:get("url"), "postgres://x")
    vm:call("delete", "mdb_1")
    vm:answer(false)
    assert_eq(#enviados(tela), 0)
    assert_eq(vm:get("url"), "postgres://x")
    vm:call("delete", "mdb_1")
    vm:answer(true)
    assert_eq(#enviados(tela), 1)
    assert_eq(vm:get("url"), "")
end

function test_trocar_de_projeto_limpa_o_que_foi_digitado()
    local tela = tela_bancos()
    aba(tela):set("name", "rascunho")
    tela:set("selected_project_id", "prj_2")
    assert_eq(aba(tela):get("name"), "")
end
