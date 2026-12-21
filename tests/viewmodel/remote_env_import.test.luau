--!nonstrict
-- O assistente "Importar de outro servidor" (remote_env_import.vm.luau): a
-- prévia vem do RemoteEnvImportPlan; importar manda só o que foi marcado; e
-- substituir o que existe pede confirmação.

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

local function nova()
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:set("screen", "shell")
    tela:set("view", "service")
    tela:set("tab", "environment")
    tela:set("selected_service", "svc_1")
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
    ]])
    tela:render()
    return tela, tela:vm("RemoteEnvImport")
end

local function ate_a_escolha()
    local tela, vm = nova()
    vm:call("open_wizard")
    vm:call("pick_server", "srv_1")
    vm:call("pick_source_project", "rp1")
    vm:call("load_plan")
    return tela, vm
end

local function ultimo(tela)
    return tela:eval([[
        return json.encode(require("infra/state").ultimo)
    ]])
end

function test_abrir_preenche_o_destino_e_lista_os_servidores()
    local _, vm = nova()
    vm:call("open_wizard")
    assert_eq(vm:get("problem"), "")
    assert_eq(vm:get("open"), true)
    assert_eq(vm:get("destination_project_id"), "p1")
    assert_eq(vm:get("destination_service_id"), "svc_1")
    assert_eq(#vm:get("servers"), 1)
end

function test_a_previa_vira_linhas_desmarcadas()
    local tela, vm = ate_a_escolha()
    assert_eq(vm:get("step"), "choose")
    assert_eq(#vm:get("variables"), 2)
    assert_eq(#vm:get("secrets"), 1)
    local plano = ultimo(tela)
    assert_true(string.find(plano, '"remote_server_id":"srv_1"', 1, true))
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

-- Aberto no painel de um projeto/serviço de OUTRO servidor: a origem vem
-- dada e só o destino é escolhido.
local function da_origem()
    local tela = nova()
    tela:set("view", "explorer")
    tela:eval([[
        local Stores = require("infra/screen_stores")
        Stores.explorer.set { explorer_content = "remote_service" }
        Stores.network.set {
            network_server_id = "srv_1",
            network_project_id = "rp1",
            network_service_id = "rs1",
        }
    ]])
    tela:render()
    local vm = tela:vm("RemoteEnvImport")
    vm:call("open_wizard")
    return tela, vm
end

function test_da_origem_a_origem_vem_dada_e_o_destino_em_branco()
    local _, vm = da_origem()
    assert_eq(vm:get("open"), true)
    assert_eq(vm:get("server_id"), "srv_1")
    assert_eq(vm:get("source_project_id"), "rp1")
    assert_eq(vm:get("source_service_id"), "rs1")
    assert_eq(vm:get("destination_project_id"), "")
    assert_eq(#vm:get("destination_projects"), 1)
end

function test_da_origem_sem_destino_nao_pede_a_previa()
    local tela, vm = da_origem()
    vm:call("load_plan")
    assert_eq(vm:get("step"), "source")
    assert_true(vm:get("problem") ~= "")
    local enviado = ultimo(tela) or ""
    assert_false(string.find(enviado, "RemoteEnvImportPlan", 1, true))
end

function test_da_origem_manda_a_origem_e_o_destino_escolhido()
    local tela, vm = da_origem()
    vm:call("pick_destination_project", "p1")
    vm:call("load_plan")
    assert_eq(vm:get("step"), "choose")
    local plano = ultimo(tela)
    assert_true(string.find(plano, '"service_id":"rs1"', 1, true))
    assert_true(string.find(plano, '"remote_server_id":"srv_1"', 1, true))
    assert_true(string.find(plano, '"project_id":"p1"', 1, true))
end
