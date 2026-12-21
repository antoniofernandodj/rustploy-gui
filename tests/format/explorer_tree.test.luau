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

--- os projetos comuns ficam na pasta Projetos, em ordem; a Infra e a Rede
--- vêm depois
function test_explorador__raiz()
    local raizes = Tree.build(entrada())
    assert_eq(raizes[1].kind, "projects_root")
    assert_eq(nomes(raizes[1].children), "blog,loja")
    assert_eq(raizes[2].kind, "infra_root")
    assert_eq(raizes[3].kind, "network_root")
    assert_eq(#raizes, 3)
    -- o projeto que hospeda a Infra não aparece como projeto comum
    for _, no in raizes[1].children do
        assert_ne(no.name, "infra")
    end
end

--- dentro do projeto: serviços, atalhos da Infra, jobs e, por último, os
--- ambientes como subpastas
function test_explorador__conteudo_do_projeto()
    local raizes = Tree.build(entrada())
    local loja = raizes[1].children[2]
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
    local caminho = "projects/p:p_loja/e:p_loja_hml/s:s_api_hml"
    assert_not_nil(indice[caminho])
    assert_eq(indice[caminho].ref, "s_api_hml")
    assert_eq(
        Tree.crumb(indice, caminho),
        "Projects › loja › homologação › api"
    )
end

--- a lista da direita mostra a pasta do nó escolhido
function test_explorador__lista_da_pasta()
    local _, indice = Tree.build(entrada())
    local pasta = Tree.folder_of(indice, "projects/p:p_loja/s:s_api")
    assert_eq(pasta.path, "projects/p:p_loja")
    local linhas = Tree.rows(pasta)
    assert_eq(#linhas, 5)
    assert_eq(linhas[1].id, "projects/p:p_loja/s:s_api")
end

--- a Infra se divide nas três categorias e mostra quantos projetos têm acesso
function test_explorador__infra()
    local raizes = Tree.build(entrada())
    local infra = raizes[2]
    assert_eq(#infra.children, 3)
    local bancos = infra.children[1]
    assert_eq(#bancos.children, 1)
    assert_eq(bancos.children[1].ref, "s_pg")
    assert_eq(bancos.children[1].kind, "infra_item")
end

--- um ambiente cuja origem sumiu fica em Projetos, para não desaparecer
function test_explorador__ambiente_sem_origem()
    local dados = entrada()
    table.remove(dados.projects, 1)
    local raizes = Tree.build(dados)
    local achou = false
    for _, no in raizes[1].children do
        if no.kind == "environment" then
            achou = true
        end
    end
    assert_true(achou)
end

--- a árvore desenhada: só os nós visíveis, com a profundidade, a seta e a
--- linha divisória antes da Infra
function test_explorador__arvore_achatada()
    local raizes, indice = Tree.build(entrada())
    local fechada = Tree.flat(raizes, {}, "")
    assert_eq(fechada[1].id, "projects")
    assert_eq(fechada[1].chevron, "assets/icons/ex-chevron-right.svg")
    assert_eq(fechada[2].id, "infra")
    assert_true(fechada[2].sep)
    assert_eq(fechada[3].id, Tree.NETWORK_PATH)
    assert_eq(#fechada, 3)
    local aberta = Tree.flat(
        raizes,
        { ["projects"] = true, ["projects/p:p_loja"] = true },
        "projects/p:p_loja/s:s_api"
    )
    assert_eq(aberta[3].svg, "assets/icons/ex-folder-open.svg")
    assert_true(aberta[3].has_content)
    assert_eq(aberta[4].id, "projects/p:p_loja/s:s_api")
    assert_eq(aberta[4].depth, 2)
    assert_true(aberta[4].selected)
    assert_eq(aberta[4].tone, "ok")
    assert_not_nil(indice["projects/p:p_loja/s:s_api"])
    assert_eq(Tree.ancestors("a/b/c")[2], "a/b")
end

--- o endereço `rp://` de um item leva de volta a ele, sem ligar para caixa
function test_explorador__endereco_ida_e_volta()
    local raizes, indice = Tree.build(entrada())
    for _, caminho in
        {
            "projects",
            "projects/p:p_loja",
            "projects/p:p_loja/s:s_api",
            "projects/p:p_loja/j:j_limpeza",
            "projects/p:p_loja/e:p_loja_hml/s:s_api_hml",
            "infra",
            "infra/c:Database",
        }
    do
        assert_not_nil(indice[caminho])
        local endereco = Tree.address(indice, caminho)
        assert_eq(Tree.resolve(raizes, endereco), caminho)
        assert_eq(Tree.resolve(raizes, string.upper(endereco)), caminho)
    end
    assert_eq(
        Tree.address(indice, "projects/p:p_loja/s:s_api"),
        "rp://loja/api"
    )
    assert_eq(Tree.resolve(raizes, "rp://"), "")
    assert_eq(Tree.resolve(raizes, "rp://loja/nada"), nil)
end

--- um detalhe longo aparece cortado, com o texto inteiro no balão
function test_explorador__detalhe_longo_cortado()
    local longo = string.rep("registro/imagem", 20)
    local dados = entrada()
    dados.services[1].service.spec.source = { Registry = { image = longo } }
    local _, indice = Tree.build(dados)
    local linha = Tree.rows(indice["projects/p:p_loja"])[1]
    assert_true(#linha.short_detail < 60)
    assert_eq(linha.detail_tip, linha.detail)
end

-- A pasta Rede (docs/plano-rede-entre-servidores.md): um servidor remoto
-- por subpasta; os projetos e serviços dele só depois de buscados.
local function com_rede()
    local dados = entrada()
    -- Passa pelo JSON como os dados do daemon: listas decodificadas não
    -- aceitam `table.clone`.
    dados.network = json.decode(json.encode {
        servers = {
            {
                id = "rs_b",
                name = "servidor-b",
                address = "b.exemplo.com:7700",
                created_at = "",
                last_status = "Reachable",
            },
            {
                id = "rs_a",
                name = "servidor-a",
                address = "a.exemplo.com:7700",
                created_at = "",
                last_status = "Unauthorized",
            },
        },
        contents = {
            rs_b = {
                projects = { { id = "rp_1", name = "pagamentos" } },
                services = {
                    rp_1 = {
                        {
                            id = "rsv_z",
                            spec = { name = "service-z", domains = {} },
                            status = "Running",
                        },
                    },
                },
                error = "",
            },
        },
    })
    return dados
end

--- sem servidor cadastrado a pasta existe e fica vazia
function test_explorador__rede_vazia()
    local raizes = Tree.build(entrada())
    local rede = raizes[3]
    assert_eq(rede.path, Tree.NETWORK_PATH)
    assert_eq(#rede.children, 0)
end

--- os servidores em ordem de nome, com o estado da última verificação; só
--- o servidor buscado tem projetos, e o serviço remoto sabe onde mora
function test_explorador__rede_servidores_e_servicos()
    local raizes, indice = Tree.build(com_rede())
    local rede = raizes[3]
    assert_eq(nomes(rede.children), "servidor-a,servidor-b")
    local a, b = rede.children[1], rede.children[2]
    assert_eq(a.kind, "remote_server")
    assert_eq(a.status_kind, "bad")
    assert_eq(#a.children, 0)
    assert_eq(b.status_kind, "ok")
    assert_eq(nomes(b.children), "pagamentos")
    local projeto = b.children[1]
    assert_eq(projeto.kind, "remote_project")
    local servico_remoto = projeto.children[1]
    assert_eq(servico_remoto.kind, "remote_service")
    assert_eq(servico_remoto.ref, "rsv_z")
    assert_eq(servico_remoto.server_ref, "rs_b")
    assert_eq(indice[servico_remoto.path], servico_remoto)
    -- um serviço remoto não é confundido com um daqui
    assert_eq(Tree.find(indice, "service", "rsv_z"), nil)
end

-- A Infra de outro servidor (docs/plano-importar-env-e-secrets-entre-
-- servidores.md, "v0.1.148"): o projeto hospedeiro some da lista de
-- projetos de lá e a Infra vira uma pasta do sistema, como aqui.
local function com_infra_remota(hospedeiro, outros)
    local dados = entrada()
    local servicos = {
        rp_loja = {
            { id = "rsv_a", spec = { name = "api", domains = {} },
              status = "Running" },
        },
        rp_host = {
            { id = "rsv_pg", spec = { name = "pg", domains = {},
              shared = { infra = true } }, status = "Running" },
        },
    }
    if outros then
        table.insert(servicos.rp_host, {
            id = "rsv_x", spec = { name = "web", domains = {} },
            status = "Running",
        })
    end
    dados.network = json.decode(json.encode {
        servers = { { id = "rs_c", name = "c", address = "c:1",
                      created_at = "", last_status = "Reachable" } },
        contents = {
            rs_c = {
                projects = {
                    { id = "rp_loja", name = "loja" },
                    { id = "rp_host", name = "Infra",
                      infra_host = hospedeiro },
                },
                services = servicos,
                infra = { {
                    category = "Database", name = "pg-prod",
                    product = "postgres",
                    service_id = "rsv_pg", status = "Running",
                    project_ids = {},
                    resources = {}, project_id = "rp_host",
                    resource_kind = "Database",
                } },
                error = "",
            },
        },
    })
    return dados
end

local function filhos_do_servidor(dados)
    local raizes = Tree.build(dados)
    return raizes[3].children[1].children
end

--- o hospedeiro marcado some dos projetos e a pasta Infra aparece
function test_explorador__rede_infra_remota_marcada()
    local filhos = filhos_do_servidor(com_infra_remota(true, false))
    assert_eq(nomes(filhos), "loja,Infra")
    local infra = filhos[2]
    assert_eq(infra.kind, "remote_infra")
    assert_eq(infra.server_ref, "rs_c")
    local categoria = infra.children[1]
    assert_eq(categoria.kind, "remote_infra_category")
    assert_eq(categoria.children[1].kind, "remote_infra_item")
    assert_eq(categoria.children[1].name, "pg-prod")
end

--- um hospedeiro antigo (sem a marca) só com itens da Infra também some
function test_explorador__rede_infra_remota_antiga()
    local filhos = filhos_do_servidor(com_infra_remota(false, false))
    assert_eq(#filhos, 2)
    assert_eq(filhos[1].kind, "remote_project")
    assert_eq(filhos[2].kind, "remote_infra")
end

--- com outro serviço dentro, o projeto continua à vista
function test_explorador__rede_projeto_infra_com_servico_comum_fica()
    local filhos = filhos_do_servidor(com_infra_remota(false, true))
    assert_eq(#filhos, 3)
end

--- servidor velho (sem InfraList): nada de pasta Infra
function test_explorador__rede_sem_infra_remota_sem_pasta()
    local raizes = Tree.build(com_rede())
    local filhos = raizes[3].children[2].children
    assert_eq(#filhos, 1)
    assert_eq(filhos[1].kind, "remote_project")
end
