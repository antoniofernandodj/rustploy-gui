--!nonstrict
-- A busca por nome (presentation/explorer_search.luau).

local Search = require("presentation/explorer_search")
local Tree = require("presentation/explorer_tree")

local function arvore()
    local roots = Tree.build {
        projects = {
            { id = "p1", name = "Loja" },
            { id = "p2", name = "API pública" },
        },
        services = {
            {
                project_name = "Loja",
                service = {
                    id = "s1",
                    status = "Running",
                    spec = {
                        name = "api",
                        project_id = "p1",
                        source = { Registry = { image = "nginx" } },
                    },
                },
            },
            {
                project_name = "Loja",
                service = {
                    id = "s2",
                    status = "Running",
                    spec = {
                        name = "minha-api",
                        project_id = "p1",
                        source = { Registry = { image = "nginx" } },
                    },
                },
            },
        },
        jobs = {},
        infra = {},
    }
    return roots
end

local function nomes(termo)
    local out = {}
    for _, node in ipairs(Search.find(arvore(), termo)) do
        table.insert(out, node.name)
    end
    return table.concat(out, ",")
end

--- maiúsculas e acentos não contam
function test_fold__sem_caixa_e_sem_acento()
    assert_eq(Search.fold("Migração ÀÇÃO"), "migracao acao")
end

--- começar com o termo vale mais do que só o conter
function test_find__comeco_do_nome_vem_antes()
    assert_eq(nomes("api"), "api,API pública,minha-api")
end

--- acha com acento o que se digitou sem, e o contrário
function test_find__acento_nos_dois_lados()
    assert_eq(nomes("publica"), "API pública")
    assert_eq(nomes("lójá"), "Loja")
end

--- as pastas fixas da árvore não são resultado
function test_find__ignora_as_pastas_fixas()
    assert_eq(nomes("projetos"), "")
end

--- termo vazio não acha nada
function test_find__vazio()
    assert_eq(nomes(""), "")
end

--- um caractere de padrão é texto comum
function test_find__caractere_de_padrao()
    assert_eq(nomes("%"), "")
    assert_eq(nomes("a-a"), "minha-api")
end
