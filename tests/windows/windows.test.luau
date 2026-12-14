--!nonstrict
-- Janelas auxiliares (cada uma é um motor isolado, aberto por open_window
-- com `data`). Aqui entra o que o init de cada ViewModel semeia e o que cada
-- ação faz SEM conexão — o caminho de rede (`fetch`) suspende e não é
-- exercitado.

-- campos que a sessão guarda fora dos stores (`State.session`)
local component = require("stores_de_tela").wrap(component)
local function sessao(tela, campo)
    return tela:eval(`return tostring(require("infra/state").session.{campo})`)
end

-- A janela não tem script: o que ela prepara ao abrir é o `init` do
-- ViewModel do corpo, que roda quando a tela é desenhada.
local function janela(caminho, ctx_inicial)
    local tela = component(caminho, ctx_inicial)
    tela:render()
    return tela
end

-- ── Exportar serviço ────────────────────────────────────────────────────────

local PLANO = {
    service_name = "api",
    project_name = "loja",
    service_env = { { key = "A" }, { key = "S", is_secret = true } },
    project_env = {
        { key = "DB", suggested = true },
        { key = "LOG" },
        { key = "TOK", is_secret = true, suggested = true },
    },
}

local function exportar(plano)
    return component(
        "views/service_export_window/service_export_window.screen.gv",
        {
            export_plan = json.encode(plano or PLANO),
            export_service_id = "svc-1",
        }
    )
end

local function linhas(tela)
    local por_chave = {}
    for _, linha in
        json.decode(tostring(tela:vm("ExportBody"):get("export_vars")) or "[]")
    do
        por_chave[linha.key] = linha
    end
    return por_chave
end

--- o init resume o plano
function test_janela_exportar_servico__o_init_resume_o_plano()
    local tela = exportar()
    assert_eq(tostring(tela:vm("ExportBody"):get("export_service")), "api")
    assert_eq(tostring(tela:vm("ExportBody"):get("export_project")), "loja")
    assert_eq(
        tostring(tela:vm("ExportBody"):get("export_service_vars")),
        "A, S 🔒"
    )
    assert_eq(tostring(tela:vm("ExportBody"):get("export_service_count")), "2")
    assert_eq(tostring(tela:vm("ExportBody"):get("export_has_vars")), "true")
    assert_eq(tela:get("export_error"), "")
end

--- as variáveis do projeto nascem marcadas só quando o serviço as cita
function test_janela_exportar_servico__as_variaveis_do_projeto_nascem()
    local tela = exportar()
    local vars = linhas(tela)
    assert_eq(vars.DB.mark, "☑")
    assert_eq(vars.LOG.mark, "☐")
    assert_eq(vars.TOK.mark, "☑")
    assert_eq(tostring(tela:vm("ExportBody"):get("export_picked_count")), "2")
end

--- as etiquetas dizem se é secret e se o serviço a cita
function test_janela_exportar_servico__as_etiquetas_dizem_se_e_secret_e_se_o()
    local vars = linhas(exportar())
    assert_eq(vars.DB.tag, "cited by the service")
    assert_eq(vars.LOG.tag, "")
    assert_eq(vars.TOK.tag, "secret · cited by the service")
end

--- alternar uma variável inverte só ela
function test_janela_exportar_servico__alternar_uma_variavel_inverte_so_ela()
    local tela = exportar()
    tela:vm("ExportBody"):call("export_toggle", "LOG")
    assert_eq(linhas(tela).LOG.mark, "☑")
    assert_eq(tostring(tela:vm("ExportBody"):get("export_picked_count")), "3")
    tela:vm("ExportBody"):call("export_toggle", "LOG")
    assert_eq(linhas(tela).LOG.mark, "☐")
    assert_eq(tostring(tela:vm("ExportBody"):get("export_picked_count")), "2")
end

--- todas, nenhuma e sugeridas
function test_janela_exportar_servico__todas_nenhuma_e_sugeridas()
    local tela = exportar()
    tela:vm("ExportBody"):call("export_all")
    assert_eq(tostring(tela:vm("ExportBody"):get("export_picked_count")), "3")
    tela:vm("ExportBody"):call("export_none")
    assert_eq(tostring(tela:vm("ExportBody"):get("export_picked_count")), "0")
    assert_eq(linhas(tela).DB.mark, "☐")
    tela:vm("ExportBody"):call("export_suggested")
    assert_eq(tostring(tela:vm("ExportBody"):get("export_picked_count")), "2")
    assert_eq(linhas(tela).LOG.mark, "☐")
end

--- o plano bloqueado repassa o motivo
function test_janela_exportar_servico__o_plano_bloqueado_repassa_o_motivo()
    local plano =
        { service_name = "x", blocked = "serviço compose não exporta" }
    assert_eq(
        tostring(exportar(plano):vm("ExportBody"):get("export_blocked")),
        "serviço compose não exporta"
    )
end

--- plano vazio ou ilegível não quebra: sem variáveis e lista []
function test_janela_exportar_servico__plano_vazio_ou_ilegivel_nao_quebra_sem()
    for _, texto in { "{}", "isso não é json" } do
        local tela = component(
            "views/service_export_window/service_export_window.screen.gv",
            { export_plan = texto }
        )
        assert_eq(tostring(tela:vm("ExportBody"):get("export_service")), "")
        assert_eq(
            tostring(tela:vm("ExportBody"):get("export_service_vars")),
            "(this service has no variables of its own)"
        )
        assert_eq(
            tostring(tela:vm("ExportBody"):get("export_service_count")),
            "0"
        )
        assert_eq(
            tostring(tela:vm("ExportBody"):get("export_has_vars")),
            "false"
        )
        assert_eq(tostring(tela:vm("ExportBody"):get("export_vars")), "[]")
        assert_eq(
            tostring(tela:vm("ExportBody"):get("export_picked_count")),
            "0"
        )
    end
end

--- mostrar o pacote sem conexão explica o que fazer
function test_janela_exportar_servico__mostrar_o_pacote_sem_conexao_explica_o()
    local tela = exportar()
    tela:vm("ExportActions"):call("show")
    assert_eq(
        tela:get("export_error"),
        "no connection — reopen the window from the app"
    )
    assert_eq(tela:vm("ExportActions"):get("yaml_preview"), "")
end

--- os valores vão no pacote por padrão
function test_janela_exportar_servico__os_valores_vao_por_padrao()
    local tela = exportar()
    assert_eq(tela:vm("ExportActions"):get("include_values"), true)
end

-- ── Logs ao vivo ────────────────────────────────────────────────────────────

local function semente(n)
    local linhas_log = {}
    for i = 1, n do
        table.insert(
            linhas_log,
            { line = "linha " .. i, timestamp = "2026-03-01T10:00:00Z" }
        )
    end
    return json.encode(linhas_log)
end

--- o histórico semeado vira texto, uma linha por evento, terminado em \\n
function test_janela_logs__o_historico_semeado_vira_texto_uma_linha_por()
    local tela = janela(
        "views/log_window/log_window.screen.gv",
        { log_window_seed = semente(3) }
    )
    assert_eq(tela:get("log_window_count"), "3")
    local texto = tela:get("log_window_logs_text") or ""
    assert_match(texto, "^%d%d:%d%d:%d%d linha 1\n")
    assert_match(texto, "linha 3\n$")
    local n = 0
    for _ in string.gmatch(texto, "[^\n]+") do
        n += 1
    end
    assert_eq(n, 3)
end

--- sem semente a janela abre vazia
function test_janela_logs__sem_semente_a_janela_abre_vazia()
    local tela = janela("views/log_window/log_window.screen.gv")
    assert_eq(tela:get("log_window_count"), "0")
    assert_eq(tela:get("log_window_logs_text"), "")
end

--- semente ilegível é tratada como vazia
function test_janela_logs__semente_ilegivel_e_tratada_como_vazia()
    local tela = janela(
        "views/log_window/log_window.screen.gv",
        { log_window_seed = "não é json" }
    )
    assert_eq(tela:get("log_window_count"), "0")
end

--- o título padrão é Logs, e o que o pai mandou vale
function test_janela_logs__o_titulo_padrao_e_logs_e_o_que_o_pai_mandou_vale()
    local tela = janela("views/log_window/log_window.screen.gv")
    assert_eq(tela:get("log_window_title"), "Logs")
    local com_titulo = janela(
        "views/log_window/log_window.screen.gv",
        { log_window_title = "api · build" }
    )
    assert_eq(com_titulo:get("log_window_title"), "api · build")
end

-- ── Novo projeto ────────────────────────────────────────────────────────────

--- o init zera as mensagens
function test_janela_novo_projeto__o_init_zera_as_mensagens()
    local tela = janela("views/new_project_form/new_project_form.screen.gv")
    assert_eq(tela:get("new_project_error"), "")
    assert_eq(tela:get("new_project_message"), "")
end

--- "Cancelar" é comando do ViewModel do formulário e fecha a janela
function test_janela_novo_projeto__cancelar_fecha_a_janela()
    local tela = janela("views/new_project_form/new_project_form.screen.gv")
    tela:eval([[
        close_window = function()
            require("infra/state").fechou = true
        end
    ]])
    tela:vm("NewProjectFields"):call("cancel")
    assert_eq(
        tela:eval([[ return tostring(require("infra/state").fechou) ]]),
        "true"
    )
end

--- sem nome, o erro fica no campo e nada é enviado
function test_janela_novo_projeto__sem_nome_o_erro_fica_no_campo()
    local tela = janela("views/new_project_form/new_project_form.screen.gv")
    local form = tela:vm("NewProjectFields")
    form:call("submit")
    assert_eq(form:get("title_failure"), "enter a name")
    assert_eq(tela:get("new_project_error"), "")
end

--- criar sem a conexão semeada manda reabrir a janela
function test_janela_novo_projeto__criar_sem_a_conexao_semeada_manda_reabrir()
    local tela = janela("views/new_project_form/new_project_form.screen.gv")
    local form = tela:vm("NewProjectFields")
    form:set("project_title", "loja")
    form:call("submit")
    assert_eq(
        tela:get("new_project_error"),
        "no connection — reopen the window from the app"
    )
    assert_eq(tela:get("new_project_busy"), "false")
end

-- ── Novo token do registry ──────────────────────────────────────────────────

--- o init abre no formulário com escopo de leitura
function test_janela_novo_token_do_registry__o_init_abre_no_formulario_com()
    local tela = janela(
        "views/new_registry_token_window/new_registry_token_window.screen.gv"
    )
    assert_eq(tela:get("new_registry_token_step"), "form")
end

--- os escopos oferecidos são pull e push
function test_janela_novo_token_do_registry__os_escopos_oferecidos_sao_pull_e()
    local escopos = json.decode(
        janela(
            "views/new_registry_token_window/"
                .. "new_registry_token_window.screen.gv"
        ):get("new_registry_token_scopes") or "[]"
    )
    assert_eq(#escopos, 2)
    assert_eq(escopos[1].id, "pull")
    assert_eq(escopos[2].id, "push")
end

--- o host do registry vem do pai, com um padrão local
function test_janela_novo_token_do_registry__o_host_do_registry_vem_do_pai()
    assert_eq(
        janela(
            "views/new_registry_token_window/"
                .. "new_registry_token_window.screen.gv"
        ):get("registry_host"),
        "127.0.0.1:5100"
    )
    assert_eq(
        janela(
            "views/new_registry_token_window/"
                .. "new_registry_token_window.screen.gv",
            { registry_host = "r.exemplo.com" }
        ):get("registry_host"),
        "r.exemplo.com"
    )
end

--- criar sem conexão e a falha de validação
function test_janela_novo_token_do_registry__criar_sem_conexao_e_a_falha_de()
    local tela = janela(
        "views/new_registry_token_window/new_registry_token_window.screen.gv"
    )
    local form = tela:vm("RegistryTokenSteps")
    assert_eq(form:get("access_scope"), "pull")
    form:call("submit")
    assert_eq(form:get("title_failure"), "enter a name")
    form:set("token_title", "ci")
    form:call("submit")
    assert_eq(
        tela:get("new_registry_token_error"),
        "no connection — reopen the window from the app"
    )
    assert_eq(tela:get("new_registry_token_step"), "form")
end

-- ── Novo serviço ────────────────────────────────────────────────────────────

local function wizard(ctx_inicial)
    local base =
        { new_service_project_name = "loja", new_service_templates = "[]" }
    for k, v in ctx_inicial or {} do
        base[k] = v
    end
    return janela(
        "views/new_service_window/new_service_window.screen.gv",
        base
    )
end

--- abre escolhendo o tipo, com o formulário zerado
function test_janela_novo_servico__abre_escolhendo_o_tipo_com_o_formulario()
    local tela = wizard()
    assert_eq(tela:get("new_service_step"), "pick_type")
    assert_eq(sessao(tela, "new_service_name"), "")
    assert_eq(tela:get("new_service_busy"), "false")
end

--- pedida para importar, abre direto no passo de importação: quem decide o
--- passo é quem abre a janela, e o init do wizard não o sobrescreve
function test_janela_novo_servico__pedida_para_importar_abre_direto_no_passo()
    local app = component("views/app.gv", { access_key = "x" })
    local passo = function(start)
        local codigo = string.gsub(
            [[
            local State = require("infra/state")
            State.api = {
                rpc = function()
                    return false, "sem rede"
                end,
            }
            local aberta = nil
            open_window = function(pedido)
                aberta = pedido.data["store.new_service.new_service_step"]
            end
            local wizard = require("handlers/services/wizard")
            wizard.open_wizard("p1", "START", false)
            return tostring(aberta)
        ]],
            "START",
            start
        )
        return app:eval(codigo)
    end
    assert_eq(passo("import"), "import_form")
    assert_eq(passo(""), "pick_type")
    assert_eq(
        wizard({ new_service_step = "import_form" }):get("new_service_step"),
        "import_form"
    )
end

--- o passo de importação nasce zerado
function test_janela_novo_servico__o_passo_de_importacao_nasce_zerado()
    local tela = wizard({ new_service_step = "import_form" })
    tela:render()
    local importar = tela:vm("ImportForm")
    assert_eq(importar:get("import_report"), false)
    assert_eq(importar:get("import_error"), "")
end

--- a busca de templates refiltra a lista visível (store da janela) a partir do
--- catálogo semeado
function test_janela_novo_servico__a_busca_refiltra_os_templates()
    local tela = wizard({
        new_service_templates = json.encode({
            {
                id = "forgejo",
                name = "Forgejo",
                description = "git",
                logo = "",
                logo_kind = "svg",
            },
            {
                id = "wordpress",
                name = "WordPress",
                description = "cms",
                logo = "",
                logo_kind = "img",
            },
        }),
    })
    tela:set("new_service_step", "pick_template")
    tela:render()
    tela:vm("TemplateSearch"):call("type_term", "word")
    local visiveis = json.decode(tela:get("new_service_templates") or "[]")
    assert_eq(#visiveis, 1)
    assert_eq(visiveis[1].id, "wordpress")
    tela:vm("TemplateSearch"):call("type_term", "")
    assert_eq(#json.decode(tela:get("new_service_templates") or "[]"), 2)
end

--- catálogo ilegível não derruba a janela
function test_janela_novo_servico__catalogo_ilegivel_nao_derruba_a_janela()
    local tela = wizard({ new_service_templates = "não é json" })
    assert_eq(tela:get("new_service_step"), "pick_type")
end

-- ── Reordenar serviços ──────────────────────────────────────────────────────

local function reordenar()
    return component(
        "views/services_reorder_window/services_reorder_window.screen.gv",
        {
            reorder_project_id = "prj-1",
            reorder_items = json.encode({
                { id = "a", name = "alfa" },
                { id = "b", name = "beta" },
                { id = "c", name = "gama" },
            }),
        }
    )
end

local function ordem(tela)
    local nomes = {}
    for _, linha in
        json.decode(
            tostring(tela:vm("ReorderBody"):get("reorder_rows")) or "[]"
        )
    do
        table.insert(nomes, linha.name)
    end
    return table.concat(nomes, ",")
end

--- o init mostra os serviços na ordem recebida, numerados
function test_janela_reordenar_servicos__o_init_mostra_a_ordem_recebida()
    local tela = reordenar()
    assert_eq(ordem(tela), "alfa,beta,gama")
    local linhas_json =
        json.decode(tostring(tela:vm("ReorderBody"):get("reorder_rows")))
    assert_eq(linhas_json[3].index, "3")
    assert_eq(tela:vm("ReorderBody"):get("reorder_error"), "")
end

--- arrastar reescreve a ordem das linhas; o que o arraste não cita vai ao fim
function test_janela_reordenar_servicos__arrastar_reescreve_a_ordem()
    local tela = reordenar()
    tela:vm("ReorderBody")
        :call("services_reorder_drag", json.encode({ "c", "a", "b" }))
    assert_eq(ordem(tela), "gama,alfa,beta")
    tela:vm("ReorderBody"):call("services_reorder_drag", json.encode({ "b" }))
    assert_eq(ordem(tela), "beta,gama,alfa")
end

--- arraste com JSON inválido não mexe na ordem
function test_janela_reordenar_servicos__json_invalido_nao_mexe_na_ordem()
    local tela = reordenar()
    tela:vm("ReorderBody"):call("services_reorder_drag", "não é json")
    assert_eq(ordem(tela), "alfa,beta,gama")
end
