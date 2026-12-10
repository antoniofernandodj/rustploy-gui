--!nonstrict
-- Settings → Manutenção pelo ViewModel (views/home/settings/maintenance/maintenance.vm.luau):
-- o formulário parte da config gravada, salvar manda a config no formato do
-- daemon e "Executar agora" confirma e exige algum recurso marcado.

local component = require("stores_de_tela").wrap(component)
local function tela_manutencao()
    local tela = component("views/app.gv", { access_key = "x" })
    tela:call("init")
    for k, v in
        {
            screen = "shell",
            view = "settings",
            settings_tab = "maintenance",
            runtime_cleanup_form = json.encode({
                enabled = true, kind = "weekly", hours = "6", time = "04:30",
                weekday = "2", containers = true, images = false,
                images_all = false, images_older_than_hours = "72",
                volumes = false, volumes_all = false, networks = false,
                build_cache = false, build_cache_older_than_hours = "168",
                warm_after = true,
            }),
        }
    do
        tela:set(k, v)
    end
    tela:eval([[
        local State = require("infra/state")
        State.enviados = {}
        State.runtime_cleanup_last_run_at_raw = "2026-12-01T03:00:00Z"
        State.api = {
            rpc_checked = function(_, command)
                if command == "RuntimeCleanupRunNow" then
                    table.insert(State.enviados, "run_now")
                    return true, {}
                end
                local config = command.RuntimeCleanupConfigSet.config
                table.insert(State.enviados, json.encode(config))
                return true, { RuntimeCleanupConfig = { config = config } }
            end,
            rpc = function() return false, "fora do teste" end,
        }
    ]])
    return tela
end

local function aba(tela)
    return tela:vm("SettingsMaintenanceTab")
end

local function enviados(tela)
    tela:eval([[ ctx.enviados_json = json.encode(require("infra/state").enviados) ]])
    return json.decode(tela:get("enviados_json"))
end

function test_o_formulario_parte_da_config_gravada()
    local vm = aba(tela_manutencao())
    assert_eq(vm:get("enabled"), true)
    assert_eq(vm:get("kind"), "weekly")
    assert_eq(vm:get("time"), "04:30")
    assert_eq(vm:get("weekday"), "2")
    assert_eq(vm:get("images_older_than_hours"), "72")
end

function test_salvar_envia_a_config_no_formato_do_daemon()
    local tela = tela_manutencao()
    local vm = aba(tela)
    vm:set("images", true)
    vm:set("images_older_than_hours", "")
    vm:call("save")
    local config = json.decode(enviados(tela)[1])
    assert_eq(config.enabled, true)
    assert_eq(config.recurrence.Weekly.weekday, 2)
    assert_eq(config.recurrence.Weekly.hour, 4)
    assert_eq(config.recurrence.Weekly.minute, 30)
    assert_eq(config.images, true)
    -- vazio volta ao padrão de uma semana
    assert_eq(config.images_older_than_hours, 168)
    -- o último resultado vai de volta como veio
    assert_eq(config.last_run_at, "2026-12-01T03:00:00Z")
end

function test_intervalo_nunca_menor_que_uma_hora()
    local tela = tela_manutencao()
    local vm = aba(tela)
    vm:set("kind", "interval")
    vm:set("hours", "0")
    vm:call("save")
    assert_eq(json.decode(enviados(tela)[1]).recurrence.IntervalHours, 1)
end

function test_executar_agora_sem_recurso_marcado_nao_pergunta_nem_envia()
    local tela = tela_manutencao()
    local vm = aba(tela)
    vm:set("containers", false)
    vm:call("run_now")
    assert_eq(vm:get("message"), "tick at least one resource")
    assert_eq(#enviados(tela), 0)
end

function test_executar_agora_confirma_antes()
    local tela = tela_manutencao()
    local vm = aba(tela)
    vm:call("run_now")
    vm:answer(false)
    assert_eq(#enviados(tela), 0)
    vm:call("run_now")
    vm:answer(true)
    assert_eq(enviados(tela)[1], "run_now")
    assert_eq(tela:get("runtime_cleanup_running"), "true")
end

local function campo(tela, kind, name)
    for _, node in tela:find_all({ kind = kind }) do
        local chave = node.attrs.value_var or node.attrs.checked_var or ""
        if string.match(chave, "^__estado%..+%." .. name .. "$") then
            return chave
        end
    end
    fail(`sem {kind} ligado a {name}`)
    return ""
end

function test_marcar_pelos_widgets()
    local tela = tela_manutencao()
    tela:input(campo(tela, "toggle", "enabled"), "false", "bool")
    assert_eq(aba(tela):get("enabled"), false)
    tela:input(campo(tela, "checkbox", "images"), "true", "bool")
    assert_eq(aba(tela):get("images"), true)
end
