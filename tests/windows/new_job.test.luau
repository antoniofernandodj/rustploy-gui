--!nonstrict
-- Janela "Novo job" (scripts/new_job_window.luau): passos do assistente e a
-- validação do formulário. Os testes de `new_job_create` só chegam
-- até onde a validação recusa — passar dela dispararia o RPC (rede).

local CAMINHO = "views/new_job_window.screen.gv"

-- O ViewModel do formulário, montado na janela já no passo "form".
local function formulario(tela)
    tela:set("new_job_step", "form")
    tela:render()
    return tela:vm("JobForm")
end

local function nova(ctx_inicial)
    local tela = component(CAMINHO, ctx_inicial)
    tela:call("init")
    return tela
end

local PROJETOS =
    json.encode({ { id = "p1", name = "loja" }, { id = "p2", name = "blog" } })
local SERVICOS = json.encode({
    { id = "s1", name = "api", project_id = "p1" },
    { id = "s2", name = "web", project_id = "p1" },
    { id = "s3", name = "wp", project_id = "p2" },
})

--- abre escolhendo o projeto, com o formulário zerado
function test_novo_job_init__abre_escolhendo_o_projeto_com_o_formulario()
    local tela = nova()
    assert_eq(tela:get("new_job_step"), "pick_project")
    local vm = formulario(tela)
    assert_eq(vm:get("new_name"), "")
    assert_eq(vm:get("compose"), "")
    assert_eq(vm:get("main_service"), "")
    assert_eq(vm:get("failure"), "")
    assert_eq(vm:get("schedule_kind"), "manual")
    assert_eq(vm:get("hours"), "6")
    assert_eq(vm:get("time"), "03:00")
    assert_eq(vm:get("weekday"), "0")
    assert_eq(vm:get("source_kind"), "compose")
    assert_eq(vm:get("compose_path"), "docker-compose.yml")
end

--- os catálogos semeados pelo pai ficam à disposição
function test_novo_job_init__os_catalogos_semeados_pelo_pai_ficam_a()
    local tela =
        nova({ new_job_projects = PROJETOS, new_job_services = SERVICOS })
    assert_eq(tela:get("new_job_projects"), PROJETOS)
    assert_eq(tela:get("new_job_services_all"), SERVICOS)
    assert_eq(tela:get("new_job_services_filtered"), "[]")
end

--- sem catálogo os projetos nascem []
function test_novo_job_init__sem_catalogo_os_projetos_nascem()
    assert_eq(nova():get("new_job_projects"), "[]")
end

--- os dias da semana vêm do formatador
function test_novo_job_init__os_dias_da_semana_vem_do_formatador()
    assert_eq(#json.decode(nova():get("weekdays") or "[]"), 7)
end

local function com_catalogo()
    return nova({ new_job_projects = PROJETOS, new_job_services = SERVICOS })
end

--- escolher o projeto filtra os serviços dele e avança
function test_novo_job_passos__escolher_o_projeto_filtra_os_servicos_dele_e()
    local tela = com_catalogo()
    tela:call("new_job_pick_project", "p1")
    assert_eq(tela:get("new_job_project_id"), "p1")
    assert_eq(tela:get("new_job_project_name"), "loja")
    assert_eq(tela:get("new_job_step"), "pick_service")
    local nomes = {}
    for _, s in json.decode(tela:get("new_job_services_filtered") or "[]") do
        table.insert(nomes, s.name)
    end
    assert_eq(nomes, { "api", "web" })
end

--- outro projeto, outros serviços
function test_novo_job_passos__outro_projeto_outros_servicos()
    local tela = com_catalogo()
    tela:call("new_job_pick_project", "p2")
    assert_eq(tela:get("new_job_project_name"), "blog")
    assert_eq(#json.decode(tela:get("new_job_services_filtered") or "[]"), 1)
end

--- projeto desconhecido não acha nome nem serviço, mas o passo avança
function test_novo_job_passos__projeto_desconhecido_nao_acha_nome_nem_servico()
    local tela = com_catalogo()
    tela:call("new_job_pick_project", "zzz")
    assert_eq(tela:get("new_job_project_name"), "")
    assert_eq(tela:get("new_job_services_filtered"), "[]")
end

--- escolher o serviço gatilho guarda o nome e vai ao formulário
function test_novo_job_passos__escolher_o_servico_gatilho_guarda_o_nome_e_vai()
    local tela = com_catalogo()
    tela:call("new_job_pick_project", "p1")
    tela:call("new_job_pick_service", "s2")
    assert_eq(tela:get("new_job_service_id"), "s2")
    assert_eq(tela:get("new_job_service_name"), "web")
    assert_eq(tela:get("new_job_step"), "form")
end

--- job autônomo: sem serviço gatilho
function test_novo_job_passos__job_autonomo_sem_servico_gatilho()
    local tela = com_catalogo()
    tela:call("new_job_pick_project", "p1")
    tela:call("new_job_pick_no_service")
    assert_eq(tela:get("new_job_service_id"), "")
    assert_eq(tela:get("new_job_service_name"), "none (standalone)")
    assert_eq(tela:get("new_job_step"), "form")
end

--- voltar recua um passo por vez
function test_novo_job_passos__voltar_recua_um_passo_por_vez()
    local tela = com_catalogo()
    tela:call("new_job_pick_project", "p1")
    tela:call("new_job_pick_service", "s1")
    assert_eq(tela:get("new_job_step"), "form")
    tela:call("new_job_back")
    assert_eq(tela:get("new_job_step"), "pick_service")
    tela:call("new_job_back")
    assert_eq(tela:get("new_job_step"), "pick_project")
    tela:call("new_job_back")
    assert_eq(tela:get("new_job_step"), "pick_project")
end

--- o tipo de recorrência
function test_novo_job_passos__o_tipo_de_recorrencia()
    local vm = formulario(nova())
    vm:call("pick_kind", "weekly")
    assert_eq(vm:get("schedule_kind"), "weekly")
end

--- trocar a fonte sem conexão só grava a escolha
function test_novo_job_fonte_git__trocar_a_fonte_sem_conexao_so_grava_a()
    local vm = formulario(nova())
    vm:call("pick_source", "git")
    assert_eq(vm:get("source_kind"), "git")
    assert_eq(vm:get("git_message"), "")
    vm:call("pick_source", "compose")
    assert_eq(vm:get("source_kind"), "compose")
end

--- escolher a conta zera repositório, repos e branches
function test_novo_job_fonte_git__escolher_a_conta_zera_repositorio_repos_e()
    local vm = formulario(nova())
    vm:set("git_repo", "a/b")
    vm:set("git_repos", json.array({ { full_name = "a/b" } }))
    vm:set("git_branches", json.array({ { name = "main" } }))
    vm:call("pick_provider", "gp1")
    assert_eq(vm:get("git_provider_id"), "gp1")
    assert_eq(vm:get("git_repo"), "")
    assert_eq(#vm:get("git_repos"), 0)
    assert_eq(#vm:get("git_branches"), 0)
end

--- escolher o repositório adota a branch padrão dele
function test_novo_job_fonte_git__escolher_o_repositorio_adota_a_branch()
    local vm = formulario(nova())
    vm:set(
        "git_repos",
        json.array({
            { full_name = "a/b", clone_url = "u1", default_branch = "main" },
        })
    )
    vm:call("pick_repo", "a/b")
    assert_eq(vm:get("git_repo"), "a/b")
    assert_eq(vm:get("git_branch"), "main")
end

--- repositório sem branch padrão deixa a branch como estava
function test_novo_job_fonte_git__repositorio_sem_branch_padrao_deixa_a()
    local vm = formulario(nova())
    vm:set(
        "git_repos",
        json.array({
            { full_name = "a/c", clone_url = "u2", default_branch = "" },
        })
    )
    vm:call("pick_repo", "a/c")
    assert_eq(vm:get("git_branch"), "")
end

-- `api_url` semeado: sem ele o envio para antes de validar qualquer campo.
local function erro_ao_criar(campos, fonte)
    local vm = formulario(
        nova({ api_url = "https://zz-teste.invalid", api_token = "t" })
    )
    if fonte then
        vm:call("pick_source", fonte)
    end
    for k, v in campos or {} do
        vm:set(k, v)
    end
    vm:call("create")
    return vm:get("failure"), vm
end

--- sem conexão manda reabrir a janela
function test_novo_job_criar_so_ate_a_validacao_recusar__sem_conexao_manda()
    local vm = formulario(nova())
    vm:set("new_name", "x")
    vm:call("create")
    assert_eq(vm:get("failure"), "no connection — reopen the window from the app")
end

--- o nome é obrigatório, mesmo só de espaços
function test_novo_job_criar_so_ate_a_validacao_recusar__o_nome_e_obrigatorio()
    assert_eq((erro_ao_criar({ new_name = "   " })), "enter a name")
    assert_eq((erro_ao_criar({})), "enter a name")
end

--- o main_service é obrigatório
function test_novo_job_criar_so_ate_a_validacao_recusar__o_main_service_e()
    local erro = erro_ao_criar({ new_name = "migrar", main_service = " " })
    assert_has(erro, "main_service")
end

--- fonte compose pede o docker-compose colado
function test_novo_job_criar_so_ate_a_validacao_recusar__fonte_compose_pede_o()
    local erro = erro_ao_criar({
        new_name = "migrar",
        main_service = "app",
        compose = "  \n ",
    })
    assert_eq(erro, "paste the job's docker-compose.yml")
end

--- fonte git pede repositório e branch
function test_novo_job_criar_so_ate_a_validacao_recusar__fonte_git_pede()
    for _, parcial in
        {
            {},
            { git_repo = "a/b" },
            { git_branch = "main" },
            { git_repo = "a/b", git_branch = "   " },
        }
    do
        local campos = { new_name = "migrar", main_service = "app" }
        for k, v in parcial do
            campos[k] = v
        end
        assert_eq(
            (erro_ao_criar(campos, "git")),
            "select repository and branch"
        )
    end
end

--- git com repositório que não está na lista pede para selecionar de novo
function test_novo_job_criar_so_ate_a_validacao_recusar__git_com_repositorio()
    local erro = erro_ao_criar({
        new_name = "migrar",
        main_service = "app",
        git_repo = "a/b",
        git_branch = "main",
    }, "git")
    assert_has(erro, "could not resolve the repository URL")
end

--- o formulário recusado não deixa o botão travado
function test_novo_job_criar_so_ate_a_validacao_recusar__o_formulario()
    local _, vm = erro_ao_criar({ new_name = "migrar" })
    assert_eq(vm:get("busy_save"), false)
    assert_eq(vm:get("status_text"), "")
end

-- ── variáveis já na criação (lista local que vai no JobCreate) ─────────────

--- ir ao formulário de um job novo zera a lista de variáveis e mostra o form
--- de adicionar
function test_novo_job_envs_na_criacao__o_formulario_tem_o_form_de_variaveis()
    local tela = com_catalogo()
    tela:call("new_job_pick_project", "p1")
    tela:call("new_job_pick_service", "s2")
    assert_eq(tela:get("new_job_env_rows"), "[]")
    assert_eq(tela:get("new_job_env_count"), "0")
    assert_not_nil(tela:render())
    assert_true(
        #tela:find_all({ kind = "checkbox", class = "env__use-secret" }) == 1,
        'falta o "usar secret" do form'
    )
end

--- adicionar, editar no lugar e remover mexem só na lista local
function test_novo_job_envs_na_criacao__adicionar_editar_e_remover()
    local tela = com_catalogo()
    tela:call("new_job_pick_project", "p1")
    tela:call("new_job_pick_no_service")
    tela:set("new_job_env_key", "  OLA ")
    tela:set("new_job_env_value", "mundo")
    tela:call("new_job_env_add")
    assert_eq(tela:get("new_job_env_count"), "1")
    assert_eq(
        tela:get("new_job_env_key"),
        "",
        "o form esvazia depois de adicionar"
    )
    tela:set("new_job_env_key", "TOKEN")
    tela:set("new_job_env_is_secret", true)
    tela:set("new_job_env_value", "API_TOKEN")
    tela:call("new_job_env_add")
    local linhas = json.decode(tela:get("new_job_env_rows"))
    assert_eq(#linhas, 2)
    assert_eq(linhas[1].key, "OLA")
    assert_eq(linhas[2].is_secret, true)
    assert_eq(linhas[2].secret, "API_TOKEN")
    -- a linha é editável no lugar: o campo lê a chave do ctx da posição
    assert_not_nil(tela:render())
    local chaves =
        tela:find_all({ kind = "textinput", class = "env__inline-key" })
    assert_eq(#chaves, 2)
    assert_eq(tela:get(chaves[1].attrs.value_var), "OLA")
    tela:call("new_job_env_row_value:1", "terra")
    assert_eq(tela:get("new_job_env_row_1_value"), "terra")
    tela:call("new_job_env_delete:1")
    linhas = json.decode(tela:get("new_job_env_rows"))
    assert_eq(#linhas, 1)
    assert_eq(linhas[1].key, "TOKEN")
end

--- secret sem escolher e chave vazia não entram
function test_novo_job_envs_na_criacao__chave_vazia_e_secret_sem_nome_fora()
    local tela = com_catalogo()
    tela:call("new_job_pick_project", "p1")
    tela:call("new_job_pick_no_service")
    tela:set("new_job_env_key", "")
    tela:call("new_job_env_add")
    tela:set("new_job_env_key", "X")
    tela:set("new_job_env_is_secret", true)
    tela:set("new_job_env_value", "")
    tela:call("new_job_env_add")
    assert_eq(tela:get("new_job_env_count"), "0")
end
