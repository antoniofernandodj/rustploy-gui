--!nonstrict
-- A árvore do Explorador (docs/plano-explorador.md): projetos como pastas,
-- ambientes como subpastas da origem, a Infra como pasta especial com atalhos
-- nos projetos que têm acesso.
local Tree = require("presentation/explorer_tree")

local function servico(id, nome, projeto, extras)
    local spec = { name = nome, project_id = projeto, domains = {} }
    for k, v in extras or {} do
        spec[k] = v
    end
    return {
        project_name = "",
        service = { id = id, spec = spec, status = "Running" },
    }
end

local function entrada()
    return {
        projects = {
            { id = "p_loja", name = "loja" },
            {
                id = "p_loja_hml",
                name = "loja-homologacao",
                environment = {
                    name = "homologação",
                    origin_project_id = "p_loja",
                },
            },
            { id = "p_blog", name = "blog" },
            { id = "p_infra", name = "infra", infra_host = true },
        },
        services = {
            servico("s_api", "api", "p_loja"),
            servico("s_worker", "worker", "p_loja"),
            servico("s_api_hml", "api", "p_loja_hml"),
            servico(
                "s_pg",
                "pg-principal",
                "p_infra",
                { product = "postgres" }
            ),
        },
        jobs = {
            {
                job = {
                    id = "j_limpeza",
                    name = "limpeza",
                    project_id = "p_loja",
                    enabled = true,
                },
                project_name = "loja",
            },
        },
        infra = {
            {
                service_id = "s_pg",
                name = "pg-principal",
                product = "postgres",
                category = "Database",
                status = "Running",
                project_id = "p_infra",
                project_ids = { "p_loja" },
                resources = {},
                resource_kind = "Database",
            },
        },
    }
end

local function nomes(lista)
    local out = {}
    for _, no in lista do
        table.insert(out, no.name)
    end
    return table.concat(out, ",")
end

--- os projetos comuns ficam na raiz, em ordem; a Infra e as telas do sistema
--- vêm depois
function test_explorador__raiz()
    local raizes = Tree.build(entrada())
    assert_eq(raizes[1].name, "blog")
    assert_eq(raizes[2].name, "loja")
    assert_eq(raizes[3].kind, "infra_root")
    assert_eq(raizes[4].kind, "system")
    -- o projeto que hospeda a Infra não aparece como projeto comum
    for _, no in raizes do
        assert_ne(no.name, "infra")
    end
end

--- dentro do projeto: serviços, atalhos da Infra, jobs e, por último, os
--- ambientes como subpastas
function test_explorador__conteudo_do_projeto()
    local raizes = Tree.build(entrada())
    local loja = raizes[2]
    assert_eq(
        nomes(loja.children),
        "api,worker,pg-principal,limpeza,homologação"
    )
    assert_eq(loja.children[3].kind, "infra_link")
    assert_eq(loja.children[4].kind, "job")
    local ambiente = loja.children[5]
    assert_eq(ambiente.kind, "environment")
    assert_true(ambiente.is_folder)
    assert_eq(nomes(ambiente.children), "api")
end

--- o caminho é a chave do índice e o que o treeview devolve
function test_explorador__indice_por_caminho()
    local _, indice = Tree.build(entrada())
    local caminho = "p:p_loja/e:p_loja_hml/s:s_api_hml"
    assert_not_nil(indice[caminho])
    assert_eq(indice[caminho].ref, "s_api_hml")
    assert_eq(Tree.crumb(indice, caminho), "loja › homologação › api")
end

--- a lista da direita mostra a pasta do nó escolhido
function test_explorador__lista_da_pasta()
    local _, indice = Tree.build(entrada())
    local pasta = Tree.folder_of(indice, "p:p_loja/s:s_api")
    assert_eq(pasta.path, "p:p_loja")
    local linhas = Tree.rows(pasta)
    assert_eq(#linhas, 5)
    assert_eq(linhas[1].id, "p:p_loja/s:s_api")
end

--- a Infra se divide nas três categorias e mostra quantos projetos têm acesso
function test_explorador__infra()
    local raizes = Tree.build(entrada())
    local infra = raizes[3]
    assert_eq(#infra.children, 3)
    local bancos = infra.children[1]
    assert_eq(#bancos.children, 1)
    assert_eq(bancos.children[1].ref, "s_pg")
    assert_eq(bancos.children[1].kind, "infra_item")
end

--- um ambiente cuja origem sumiu fica na raiz, para não desaparecer
function test_explorador__ambiente_sem_origem()
    local dados = entrada()
    table.remove(dados.projects, 1)
    local raizes = Tree.build(dados)
    local achou = false
    for _, no in raizes do
        if no.kind == "environment" then
            achou = true
        end
    end
    assert_true(achou)
end

--- a árvore desenhada: só os nós visíveis, com a profundidade, a seta e a
--- linha divisória antes da Infra e das pastas do sistema
function test_explorador__arvore_achatada()
    local raizes, indice = Tree.build(entrada())
    local fechada = Tree.flat(raizes, {}, "")
    assert_eq(fechada[1].name, "blog")
    assert_eq(fechada[2].id, "p:p_loja")
    assert_eq(fechada[2].chevron, "assets/icons/ex-chevron-right.svg")
    assert_eq(fechada[3].id, "infra")
    assert_true(fechada[3].sep)
    assert_true(fechada[4].sep)
    assert_false(fechada[5].sep)
    local aberta =
        Tree.flat(raizes, { ["p:p_loja"] = true }, "p:p_loja/s:s_api")
    assert_eq(aberta[2].svg, "assets/icons/ex-folder-open.svg")
    assert_eq(aberta[3].id, "p:p_loja/s:s_api")
    assert_eq(aberta[3].depth, 1)
    assert_true(aberta[3].selected)
    assert_eq(aberta[3].tone, "ok")
    assert_not_nil(indice["p:p_loja/s:s_api"])
    assert_eq(Tree.ancestors("a/b/c")[2], "a/b")
end
