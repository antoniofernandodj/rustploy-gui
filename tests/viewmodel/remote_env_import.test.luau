--!nonstrict
-- O assistente "Importar de outro servidor" (remote_env_import.vm.luau), em
-- quatro passos: De onde → Para onde → O quê → Resumo. A prévia vem do
-- RemoteEnvImportPlan; importar manda só o que foi marcado; substituir o que
-- existe pede confirmação. Aberto das Propriedades de um item de outro
-- servidor, a origem vem dada e o que estava marcado já vem marcado.

local component = require("stores_de_tela").wrap(component)

local PLANO = [[{
    "variables": [
        {"key": "PORT", "value": {"Plain": "80"}, "here": "absent"},
        {"key": "DB", "value": {"Secret": "DB_PASS"}, "here": "different"}
    ],
    "secrets": [
        {"name": "DB_PASS", "source_scope": "project", "exists_here": false}
    ]
}]]

local function nova(seed)
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:set("screen", "shell")
    tela:set("view", "explorer")
    tela:eval([[
        local State = require("infra/state")
        State.enviados = {}
        State.plano = ]] .. string.format("%q", PLANO) .. [[
        State.snap = {
            projects = { { id = "p1", name = "loja" } },
            services = { { service = {
                id = "svc_1",
                spec = { project_id = "p1", name = "api" },
            } } },
        }
        State.api = {
            rpc_checked = function(_, command)
                if type(command) == "string" then
                    table.insert(State.enviados, command)
                    return true, { RemoteServers = {
                        { id = "srv_1", name = "outro" },
                    } }
                end
                local name = next(command)
                table.insert(State.enviados, name)
                State.ultimo = command
                if name == "RemoteRpc" then
                    return true, { Projects = {
                        { id = "rp1", name = "remoto" },
                    } }
                elseif name == "RemoteEnvImportPlan" then
                    return true, {
                        RemoteEnvImportPlan = json.decode(State.plano),
                    }
                elseif name == "RemoteEnvImport" then
                    return true, { RemoteEnvImported = {
                        { kind = "variable", name = "DB",
                          outcome = "replaced" },
                    } }
                end
                return true, {}
            end,
            rpc = function()
                return false, "sem snapshot no teste"
            end,
        }
        require("infra/screen_stores").explorer.set {
            explorer_import_seed = ]] .. string.format("%q", seed or "") .. [[,
            explorer_import = true,
        }
    ]])
    tela:render()
    return tela, tela:vm("RemoteEnvImport")
end

local function ultimo(tela)
    return tela:eval([[
        return json.encode(require("infra/state").ultimo)
    ]])
end

-- Do começo: a origem é escolhida e o assistente anda até a escolha.
local function ate_a_escolha()
    local tela, vm = nova()
    vm:call("pick_server", "srv_1")
    vm:call("pick_source_project", "rp1")
    vm:call("to_destination")
    vm:call("pick_destination_project", "p1")
    vm:call("load_plan")
    return tela, vm
end

function test_abrir_do_menu_comeca_em_de_onde_e_lista_os_servidores()
    local _, vm = nova()
    assert_eq(vm:get("problem"), "")
    assert_eq(vm:get("step"), "source")
    assert_eq(vm:get("fixed_source"), false)
    assert_eq(#vm:get("servers").data, 1)
    assert_eq(#vm:get("destination_projects"), 1)
end

function test_sem_a_origem_nao_avanca()
    local _, vm = nova()
    vm:call("to_destination")
    assert_eq(vm:get("step"), "source")
    assert_true(vm:get("problem") ~= "")
end

function test_os_quatro_passos_e_o_voltar()
    local _, vm = ate_a_escolha()
    assert_eq(vm:get("step"), "choose")
    assert_eq(vm:get("step_number"), 3)
    vm:call("back")
    assert_eq(vm:get("step"), "destination")
    vm:call("back")
    assert_eq(vm:get("step"), "source")
end

function test_sem_destino_nao_pede_a_previa()
    local tela, vm = nova()
    vm:call("pick_server", "srv_1")
    vm:call("pick_source_project", "rp1")
    vm:call("to_destination")
    vm:call("load_plan")
    assert_eq(vm:get("step"), "destination")
    assert_true(vm:get("problem") ~= "")
    local enviado = ultimo(tela) or ""
    assert_false(string.find(enviado, "RemoteEnvImportPlan", 1, true))
end

function test_a_previa_vira_linhas_desmarcadas()
    local tela, vm = ate_a_escolha()
    assert_eq(#vm:get("variables"), 2)
    assert_eq(#vm:get("secrets"), 1)
    local plano = ultimo(tela)
    assert_true(string.find(plano, '"remote_server_id":"srv_1"', 1, true))
    assert_true(string.find(plano, '"project_id":"p1"', 1, true))
end

function test_importar_manda_so_o_marcado_e_mantem_por_padrao()
    local tela, vm = ate_a_escolha()
    vm:call("toggle_variable", "DB", true)
    vm:call("import")
    local enviado = ultimo(tela)
    assert_true(string.find(enviado, '"variables":["DB"]', 1, true))
    assert_true(string.find(enviado, '"secrets":["DB_PASS"]', 1, true))
    assert_true(string.find(enviado, '"on_exists":"Keep"', 1, true))
    assert_eq(vm:get("step"), "done")
    assert_eq(vm:get("step_number"), 4)
end

function test_substituir_cancelado_nao_manda_nada()
    local tela, vm = ate_a_escolha()
    vm:call("toggle_variable", "DB", true)
    vm:set("replace", true)
    vm:call("import")
    tela:answer(false)
    assert_eq(vm:get("step"), "choose")
    assert_false(string.find(ultimo(tela), 'RemoteEnvImport"', 1, true))
end

function test_substituir_confirmado_manda_Replace()
    local tela, vm = ate_a_escolha()
    vm:call("toggle_variable", "DB", true)
    vm:set("replace", true)
    vm:call("import")
    tela:answer(true)
    assert_true(string.find(ultimo(tela), '"on_exists":"Replace"', 1, true))
end

-- Aberto das Propriedades de um serviço de outro servidor.
local SEMENTE = '{"server_id":"srv_1","project_id":"rp1",'
    .. '"service_id":"rs1","variables":["DB"],"secrets":[]}'

function test_das_propriedades_a_origem_vem_dada_e_pula_o_de_onde()
    local _, vm = nova(SEMENTE)
    assert_eq(vm:get("fixed_source"), true)
    assert_eq(vm:get("step"), "destination")
    assert_eq(vm:get("server_id"), "srv_1")
    assert_eq(vm:get("source_service_id"), "rs1")
    assert_eq(vm:get("destination_project_id"), "")
    -- sem "De onde" para voltar
    vm:call("back")
    assert_eq(vm:get("step"), "destination")
end

function test_das_propriedades_o_que_estava_marcado_vem_marcado()
    local tela, vm = nova(SEMENTE)
    vm:call("pick_destination_project", "p1")
    vm:call("load_plan")
    assert_eq(vm:get("step"), "choose")
    local plano = ultimo(tela)
    assert_true(string.find(plano, '"service_id":"rs1"', 1, true))
    local linhas = vm:get("variables")
    assert_eq(linhas[2].chosen, true) -- DB
    assert_eq(linhas[1].chosen, false) -- PORT
    -- DB aponta para o secret DB_PASS: veio marcado junto
    assert_eq(vm:get("secrets")[1].chosen, true)
end

-- Abrir de novo (outra sessão) recomeça do "De onde", sem o resumo antigo.
function test_reabrir_recomeca_do_passo_um()
    local tela, vm = ate_a_escolha()
    assert_eq(vm:get("step"), "choose")
    tela:eval([[
        local remote = require("handlers/shell/explorer_remote")
        remote.close_import()
        remote.open_import(nil)
    ]])
    tela:render()
    local novo = tela:vm("RemoteEnvImport")
    assert_eq(novo:get("step"), "source")
    assert_eq(novo:get("source_project_id"), "")
end

-- Trocar de servidor busca os projetos dele; a falha aparece e dá para tentar
-- de novo.
function test_os_projetos_seguem_o_servidor_escolhido()
    local _, vm = nova()
    assert_eq(#vm:get("projects").data, 0)
    vm:call("pick_server", "srv_1")
    assert_eq(vm:get("projects").data[1].name, "remoto")
    vm:reject("projects", "fora do ar")
    assert_eq(vm:get("load_problem"), "fora do ar")
    vm:call("retry_load")
    assert_eq(vm:get("load_problem"), "")
    assert_eq(#vm:get("projects").data, 1)
end
