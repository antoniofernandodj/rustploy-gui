--!nonstrict
local Git = require("presentation/git")
local Registry = require("presentation/registry")
local RuntimeCleanup = require("presentation/runtime_cleanup")

--- provedor conectado mostra o @login
function test_provedor_conectado_mostra_o_login()
    local rows = json.decode(Git.git_providers({
        {
            id = "p1",
            name = "gh",
            kind = "Github",
            base_url = "https://github.com",
            auth_mode = "OAuth",
            account = { login = "ana" },
        },
    }))
    assert_eq(#rows, 1)
    assert_eq(rows[1].display, "gh (@ana)")
    assert_eq(rows[1].account, "@ana")
    assert_eq(rows[1].connected, true)
    assert_eq(rows[1].kind, "GitHub")
    assert_eq(rows[1].auth_mode, "OAuth2")
end

--- provedor sem conta diz que não está conectado
function test_provedor_sem_conta_diz_que_nao_esta_conectado()
    local rows = json.decode(Git.git_providers({
        { id = "p2", name = "meu-gitea", kind = "Gitea", auth_mode = "Pat" },
    }))
    assert_eq(rows[1].connected, false)
    assert_eq(rows[1].display, "meu-gitea — not connected")
    assert_eq(rows[1].account_login, "not connected")
    assert_eq(rows[1].auth_mode, "PAT")
    assert_eq(rows[1].kind, "Gitea")
end

--- tipo desconhecido aparece como veio, e ausente como Git
function test_tipo_desconhecido_aparece_como_veio_e_ausente_como_git()
    local rows = json.decode(
        Git.git_providers({ { name = "a", kind = "Gitlab" }, { name = "b" } })
    )
    assert_eq(rows[1].kind, "Gitlab")
    assert_eq(rows[2].kind, "Git")
end

--- listas vazias viram [] e não {}
function test_listas_vazias_viram_e_nao()
    assert_eq(Git.git_providers(nil), "[]")
    assert_eq(json.encode(Git.git_repos({})), "[]")
    assert_eq(json.encode(Git.git_branches(nil)), "[]")
end

--- repositórios marcam private/public e branches só carregam o nome
function test_repositorios_marcam_private_public_e_branches_so_carregam_o()
    local repos = Git.git_repos({
        {
            full_name = "a/b",
            clone_url = "u",
            default_branch = "main",
            private = true,
        },
        { full_name = "a/c", clone_url = "v", default_branch = "dev" },
    })
    assert_eq(repos[1].private, "private")
    assert_eq(repos[2].private, "public")
    local branches = Git.git_branches({ { name = "main", extra = 1 } })
    assert_eq(branches[1].name, "main")
    assert_nil(branches[1].extra)
end

--- repositório renomeado é reconhecido pelo ID, e sem ID vale a URL
function test_repositorio_renomeado_e_reconhecido_pelo_id()
    local novo = { id = "7", full_name = "a/novo", clone_url = "novo" }
    assert_true(Git.is_same_repo(novo, "antigo", "7"))
    assert_false(Git.is_same_repo(novo, "novo", "8"))
    assert_true(Git.is_same_repo(novo, "novo", nil))
    assert_true(Git.is_same_repo(novo, "novo", ""))
    assert_false(Git.is_same_repo(novo, "antigo", nil))
    -- daemon de antes do campo: a lista vem sem ID
    assert_true(Git.is_same_repo({ clone_url = "u" }, "u", "7"))
end

--- repos filtra pelo termo e formata contagem e tamanho
function test_format_registry__repos_filtra_pelo_termo_e_formata_contagem_e()
    local rows = json.decode(Registry.repos({
        {
            name = "api",
            tag_count = 3,
            size_bytes = 5 * 1024 * 1024,
            created_at = "2026-03-01T10:00:00Z",
        },
        { name = "web" },
    }, "ap"))
    assert_eq(#rows, 1)
    assert_eq(rows[1].name, "api")
    assert_eq(rows[1].tag_count, "3")
    assert_eq(rows[1].size, "5 MB")
end

--- repos sem termo traz todos, com defaults seguros
function test_format_registry__repos_sem_termo_traz_todos_com_defaults()
    local rows = json.decode(Registry.repos({ { name = "web" } }, ""))
    assert_eq(rows[1].tag_count, "0")
    assert_eq(rows[1].size, "—")
    assert_eq(rows[1].created, "")
    assert_eq(Registry.repos({ { name = "web" } }, "zzz"), "[]")
end

--- tags encurtam o digest para 12 e guardam o completo
function test_format_registry__tags_encurtam_o_digest_para_12_e_guardam_o()
    local rows = Registry.tags({
        {
            tag = "v1",
            digest = "sha256:0123456789abcdef",
            media_type = "m",
            size_bytes = 2048,
            updated_at = "2026-03-01T10:00:00Z",
        },
    })
    assert_eq(rows[1].digest, "sha256:01234")
    assert_eq(rows[1].digest_full, "sha256:0123456789abcdef")
    assert_eq(rows[1].size, "2 KB")
end

--- tokens que nunca foram usados dizem nunca
function test_format_registry__tokens_que_nunca_foram_usados_dizem_nunca()
    local rows = json.decode(Registry.tokens({
        { name = "ci", scope = "push", created_at = "2026-03-01T10:00:00Z" },
        {
            name = "dev",
            scope = "pull",
            created_at = "2026-03-01T10:00:00Z",
            last_used_at = "2026-03-02T10:00:00Z",
        },
    }))
    assert_eq(rows[1].last_used, "nunca")
    assert_match(rows[2].last_used, "^%d%d/%d%d %d%d:%d%d$")
end

--- resource_label traduz os conhecidos e devolve o resto
function test_format_runtime_cleanup__resource_label_traduz_os_conhecidos_e()
    assert_eq(RuntimeCleanup.resource_label("images"), "images")
    assert_eq(RuntimeCleanup.resource_label("build_cache"), "build cache")
    assert_eq(RuntimeCleanup.resource_label("outro"), "outro")
end

--- sem execução anterior
function test_format_runtime_cleanup__sem_execucao_anterior()
    assert_eq(RuntimeCleanup.last_run_summary(nil), "has not run yet")
end

--- resumo soma os bytes e lista cada recurso
function test_format_runtime_cleanup__resumo_soma_os_bytes_e_lista_cada()
    local texto = RuntimeCleanup.last_run_summary({
        at = "2026-03-01T10:00:00Z",
        results = {
            {
                resource = "images",
                count = 3,
                reclaimed_bytes = 2 * 1024 * 1024,
            },
            { resource = "volumes", count = 1, reclaimed_bytes = 1024 * 1024 },
        },
    })
    assert_has(texto, "3 MB liberados")
    assert_has(texto, "(images 3, volumes 1)")
    assert_eq(string.find(texto, "falharam", 1, true), nil)
end

--- um recurso com erro avisa e não soma contagem
function test_format_runtime_cleanup__um_recurso_com_erro_avisa_e_nao_soma()
    local texto = RuntimeCleanup.last_run_summary({
        at = "2026-03-01T10:00:00Z",
        results = { { resource = "networks", error = "boom" } },
    })
    assert_has(texto, "networks: error")
    assert_has(texto, "some resources failed, see the daemon logs")
end

--- execução sem resultados mostra só o cabeçalho
function test_format_runtime_cleanup__execucao_sem_resultados_mostra_so_o()
    local texto = RuntimeCleanup.last_run_summary({
        at = "2026-03-01T10:00:00Z",
        results = {},
    })
    assert_has(texto, "liberados")
    assert_eq(string.find(texto, "(", 1, true), nil)
end
