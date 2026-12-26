--!nonstrict
-- Handlers que só mexem nos stores, ou que não fazem nada sem conexão:
-- deploy_queue, secrets e bundle. Sem `State.api` eles têm de ser inertes —
-- nem toast, nem mudança de contexto —, porque o botão pode ser clicado no
-- instante em que a sessão cai.

-- campos que a sessão guarda fora dos stores (`State.session`)
local component = require("stores_de_tela").wrap(component)
local function sessao(tela, campo)
    return tela:eval(`return tostring(require("infra/state").session.{campo})`)
end

local function fila()
    return viewmodel_test("views/home/deploy_engine/fila/fila.vm.luau", {})
end

-- Abre a aba `aba` das configurações e devolve o ViewModel `alias` dela.
local function vm_da_aba(tela, aba, alias)
    tela:set("screen", "shell")
    tela:set("view", "settings")
    tela:set("settings_tab", aba)
    return tela:vm(alias)
end

local function nova(ctx_inicial)
    local tela = component("views/app.gv", ctx_inicial)
    tela:call("init")
    return tela
end

--- cancelar, promover, reordenar e pausar são inertes
function test_deploy_queue_sem_conexao__cancelar_promover_reordenar_e_pausar()
    local tela = nova({ deploy_engine_paused = false })
    tela:eval([[ require("infra/state").api = nil ]])
    local vm = fila()
    vm:call("queue_cancel", "d1")
    vm:call("queue_promote", "d1")
    vm:call("queue_reorder", [=[["d1","d2"]]=])
    vm:call("queue_toggle_pause")
    assert_eq(#tela:toasts(), 0)
    assert_eq(tela:get("deploy_engine_paused"), "false")
end

--- id vazio também não faz nada
function test_deploy_queue_sem_conexao__id_vazio_tambem_nao_faz_nada()
    local tela = nova()
    local vm = fila()
    vm:call("queue_cancel", "")
    vm:call("queue_promote", "")
    assert_eq(#tela:toasts(), 0)
end

-- O painel só faz sentido para um deploy ATIVO: open_detail marca o serviço e
-- logo em seguida refresh_deploy_engine_detail procura esse id entre os
-- deploys ativos do snapshot. Sem snapshot (ou sem esse id lá) o deploy já
-- terminou, e o painel se fecha em vez de ficar apontando para o nada.
--- sem um deploy ativo com esse id, o painel se fecha na hora
function test_deploy_queue_detalhe_do_deploy__sem_um_deploy_ativo_com_esse_id()
    local tela = nova()
    local tela = nova({
        screen = "shell",
        view = "deploy_engine",
        deploy_engine_tab = "executando",
    })
    tela:vm("EngineExecutandoTab"):call("deploy_engine_open_detail", "svc-9")
    assert_eq(sessao(tela, "deploy_engine_detail_id"), "")
    assert_eq(tela:get("deploy_engine_detail_open"), "false")
end

--- fechar limpa o id e desmarca aberto
function test_deploy_queue_detalhe_do_deploy__fechar_limpa_o_id_e_desmarca()
    local tela = nova({
        screen = "shell",
        view = "deploy_engine",
        deploy_engine_tab = "executando",
        deploy_engine_detail_open = true,
    })
    tela:eval(
        [[ require("infra/state").session.deploy_engine_detail_id = "svc-9" ]]
    )
    tela:vm("EngineExecutandoTab"):call("deploy_engine_close_detail")
    assert_eq(sessao(tela, "deploy_engine_detail_id"), "")
    assert_eq(tela:get("deploy_engine_detail_open"), "false")
end

--- adicionar sem projeto ou sem conexão não faz nada
function test_secrets__adicionar_sem_projeto_ou_sem_conexao_nao_faz_nada()
    for _, inicial in { {}, { selected_project_id = "p1" } } do
        local tela = nova(inicial)
        local gravou = tela:eval([[
            local Secrets = require("handlers/projects/secrets")
            return tostring(Secrets.add_secret("A", "1"))
        ]])
        assert_eq(gravou, "false")
        assert_eq(#tela:toasts(), 0)
    end
end

--- apagar sem projeto ou com nome vazio não pergunta nem faz nada
function test_secrets__apagar_sem_projeto_ou_com_nome_vazio_nao_pergunta_nem()
    local function aba(inicial)
        inicial.screen = "shell"
        inicial.view = "project_services"
        inicial.project_tab = "secrets"
        inicial.project_loading = false
        inicial.project_secrets_count = 1
        inicial.project_secrets = { { name = "A", name_display = "A" } }
        local tela = nova(inicial)
        return tela, tela:vm("ProjectSecretsTab")
    end
    local tela, vm = aba({})
    vm:call("secret_delete", "X")
    local com_projeto, vm2 = aba({ selected_project_id = "p1" })
    vm2:call("secret_delete", "")
    assert_eq(#tela:toasts() + #com_projeto:toasts(), 0)
end

--- sem conexão ou sem serviço escolhido não abre janela nem avisa
function test_bundle_exportar_servico__sem_conexao_ou_sem_servico_escolhido()
    local tela = nova({ selected_service = "svc-1" })
    tela:eval([[ require("handlers/services/bundle").open_export_window("") ]])
    tela:eval(
        [[ require("handlers/services/bundle").open_export_window("svc-2") ]]
    )
    assert_eq(#tela:toasts(), 0)
end

-- Aba Atualizações (Command::CheckUpdate). Sem conexão o botão é inerte, como
-- o resto: nem toast, nem mensagem "verificando…" presa na tela.
--- o init semeia as chaves da aba e a lista de abas a inclui
function test_atualizacoes__o_init_semeia_as_chaves_e_a_aba()
    local tela = nova()
    assert_eq(tela:get("update_current_version"), "")
    assert_eq(tela:get("update_latest_version"), "")
    assert_eq(tela:get("update_checked_at_label"), "")
    assert_eq(tela:get("update_is_available"), "false")
    assert_eq(tela:get("update_release_url"), "")
    assert_eq(tela:get("update_message"), "")
    assert_eq(tela:get("update_progress_message"), "")
    assert_eq(tela:get("update_is_helper_available"), "false")
    assert_eq(tela:get("update_app_current_version"), "")
    assert_eq(tela:get("update_app_is_available"), "false")
    assert_eq(tela:get("update_app_can_update"), "false")
    assert_eq(sessao(tela, "update_app_deb_url"), "")
    assert_eq(sessao(tela, "update_app_install_kind"), "")
    assert_true(
        string.find(tela:get("update_app_apply_hint"), "password", 1, true)
            ~= nil
    )
    assert_true(
        string.find(
            tela:get("update_app_manual_command"),
            "install.sh",
            1,
            true
        ) ~= nil
    )
    assert_true(
        string.find(tela:get("update_install_command"), "install.sh", 1, true)
            ~= nil
    )
    -- As abas são `state` do ViewModel da tela Settings: confere a ordem (a
    -- última é Idioma) e os padrões da sincronização.
    local abas =
        json.encode(vm_da_aba(tela, "updates", "HomeSettings"):get("tabs"))
    local ids = {}
    for id in string.gmatch(abas, '"id":"([a-z]+)"') do
        table.insert(ids, id)
    end
    assert_eq(ids, {
        "web",
        "git",
        "maintenance",
        "gitsync",
        "email",
        "backups",
        "recoverykey",
        "recover",
        "servers",
        "updates",
        "language",
    })
    assert_eq(ids[#ids], "language")
    -- O formulário da sincronização nasce com padrões (o markup nunca lê
    -- `nil`).
    assert_eq(tela:get("state_git_form_mode"), "off")
    assert_eq(tela:get("state_git_form_branch"), "main")
    assert_eq(tela:get("state_git_alert_message"), "")
end

--- verificar sem conexão não faz nada
function test_atualizacoes__verificar_sem_conexao_nao_faz_nada()
    local tela = nova()
    vm_da_aba(tela, "updates", "SettingsUpdatesTab"):call("update_check_now")
    assert_eq(#tela:toasts(), 0)
    assert_eq(tela:get("update_message"), "")
    assert_eq(tela:get("update_is_available"), "false")
end

--- o init não pisa numa consulta que já estava no contexto
function test_atualizacoes__o_init_nao_pisa_no_resultado_anterior()
    local tela = nova({
        update_latest_version = "0.2.0",
        update_is_available = true,
    })
    assert_eq(tela:get("update_latest_version"), "0.2.0")
    assert_eq(tela:get("update_is_available"), "true")
end

--- atualizar e reverter sem conexão não fazem nada (nem pedem confirmação)
function test_atualizacoes__atualizar_e_reverter_sem_conexao_nao_fazem_nada()
    local tela = nova()
    local vm = vm_da_aba(tela, "updates", "SettingsUpdatesTab")
    vm:call("update_apply")
    vm:call("update_rollback")
    assert_eq(#tela:toasts(), 0)
    assert_eq(tela:get("update_progress_message"), "")
end

--- atualizar o app sem a ponte nativa (como nos testes) não faz nada
function test_atualizacoes__atualizar_o_app_sem_ponte_nativa_nao_faz_nada()
    local tela = nova()
    tela:eval([[ require("handlers/settings/settings").update_app_apply() ]])
    vm_da_aba(tela, "updates", "SettingsUpdatesTab"):call("update_check_now")
    assert_eq(#tela:toasts(), 0)
    assert_eq(tela:get("update_app_message"), "")
end

--- as ações da aba Variáveis do projeto existem no VM (editor .env abre e
--- fecha; apagar/reordenar sem conexão não fazem nada)
function test_project_env__acoes_da_aba_existem_no_vm()
    local tela = nova({
        screen = "shell",
        view = "project_services",
        project_tab = "env",
        project_loading = false,
        project_env = { { key = "__c0", value = "# c", kind = "comment" } },
    })
    local vm = tela:vm("ProjectEnvTab")
    vm:call("project_env_text_toggle")
    assert_eq(tela:get("project_env_text_open"), "true")
    vm:call("project_env_export")
    assert_eq(tela:get("project_env_text_open"), "true")
    vm:call("project_env_reorder")
    assert_eq(#tela:toasts(), 0)
end

--- a aba Jobs do serviço se refaz com a fila de pré-deploy ainda no padrão do
--- store (uma tabela, não JSON): o apply_snapshot chama isto a cada snapshot,
--- e um json.decode da tabela abortava o snapshot inteiro ("Loading data…"
--- para sempre)
function test_service_jobs__fila_no_padrao_do_store_nao_aborta()
    local tela = component("views/app.gv", { access_key = "x" })
    tela:call("init")
    local contou = tela:eval([[
        require("infra/state").snap = { jobs = {} }
        require("handlers/services/service_jobs").update()
        local Stores = require("infra/screen_stores")
        return tostring(Stores.service.service_jobs_count)
    ]])
    assert_eq(contou, "0")
end

--- cada snapshot sobe a revisão das listas do Runtime: a gravação no store é
--- por `set` (um `Stores.x.campo += 1` é erro no glacier-ui 0.184 e abortava o
--- snapshot inteiro, achado no smoke da v0.1.138)
function test_stream__rebuild_lists_sobe_a_revisao_do_runtime()
    local tela = component("views/app.gv", { access_key = "x" })
    tela:call("init")
    local revisoes = tela:eval([[
        require("infra/state").snap = { jobs = {} }
        local Stores = require("infra/screen_stores")
        local antes = Stores.runtime_shared.snap_rev
        require("handlers/shell/stream").rebuild_lists()
        local depois = Stores.runtime_shared.snap_rev
        return tostring(antes) .. "->" .. tostring(depois)
    ]])
    assert_eq(revisoes, "0->1")
end

--- o andamento da recuperação sobe a revisão que faz a aba reler (mesma
--- armadilha do `+=` num campo de store)
function test_recover__apply_sobe_a_revisao()
    local tela = component("views/app.gv", { access_key = "x" })
    tela:call("init")
    local revisoes = tela:eval([[
        local Stores = require("infra/screen_stores")
        local antes = Stores.settings.recover_rev
        require("handlers/settings/recover").apply({ phase = "idle" })
        return tostring(antes) .. "->" .. tostring(Stores.settings.recover_rev)
    ]])
    assert_eq(revisoes, "0->1")
end
