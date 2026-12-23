--!nonstrict
-- "Infra" e "Projects"/"Projetos" são pastas do sistema: nenhum projeto da
-- pessoa pode ter esses nomes, nem ao criar, nem ao renomear. E o projeto que
-- hospeda a Infra não aparece em lista nenhuma.

local component = require("stores_de_tela").wrap(component)

local function nova()
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:set("screen", "shell")
    tela:set("view", "explorer")
    tela:eval([[
        local State = require("infra/state")
        State.enviados = {}
        local snapshot = {
            projects = {
                { id = "p_loja", name = "loja" },
                { id = "p_host", name = "Infra", infra_host = true },
            },
            services = {},
            jobs = {},
        }
        State.api = {
            fetch = function(_self, comando)
                if comando == "ProjectList" then
                    return { Projects = snapshot.projects }
                end
                return nil, "sem daemon no teste"
            end,
            rpc = function(_self, comando)
                if comando == "Snapshot" then
                    return true, { Snapshot = json.encode(snapshot) }
                end
                return false, "sem daemon no teste"
            end,
            rpc_checked = function(_self, comando)
                local nome = next(comando)
                table.insert(State.enviados, nome)
                return true, {}
            end,
        }
        require("handlers/shell/stream").refresh_now()
        require("handlers/shell/explorer").publish()
    ]])
    return tela
end

local function enviados(tela)
    return tela:eval([[
        return table.concat(require("infra/state").enviados, " ")
    ]])
end

--- o hospedeiro sai da lista na entrada; o resto do app só vê os da pessoa
function test_infra__o_hospedeiro_nao_e_listado()
    local tela = nova()
    assert_eq(
        tela:eval([[
            local nomes = {}
            for _, p in require("infra/state").snap.projects do
                table.insert(nomes, p.name)
            end
            return table.concat(nomes, ",")
        ]]),
        "loja"
    )
    assert_true(
        tela:eval([[ return require("infra/state").infra_hosts.p_host ]])
    )
end

--- a regra do nome: qualquer caixa, com espaços; um nome que só começa com
--- "Infra" serve
function test_infra__nome_reservado()
    local tela = nova()
    assert_eq(
        tela:eval([[
            local Name = require("domain/project_name")
            local out = {}
            local nomes = {
                "Infra",
                " infra ",
                "PROJECTS",
                "projetos",
                "Infraestrutura",
                "projeto",
                "loja",
            }
            for _, nome in nomes do
                table.insert(out, tostring(Name.problem(nome) ~= nil))
            end
            return table.concat(out, ",")
        ]]),
        "true,true,true,true,false,false,false"
    )
end

--- o diálogo "Novo projeto" avisa enquanto se digita e não envia
function test_infra__criar_com_o_nome_reservado()
    local tela = nova()
    tela:eval([[
        local Actions = require("handlers/shell/explorer_actions")
        Actions.type_project_name("infra")
        Actions.create_project()
    ]])
    assert_ne(
        tela:eval([[
            local Stores = require("infra/screen_stores")
            return Stores.explorer.explorer_new_project_problem
        ]]),
        ""
    )
    assert_eq(enviados(tela), "")
    tela:eval([[
        local Actions = require("handlers/shell/explorer_actions")
        Actions.type_project_name("blog")
        Actions.create_project()
    ]])
    assert_eq(
        tela:eval([[
            local Stores = require("infra/screen_stores")
            return Stores.explorer.explorer_new_project_problem
        ]]),
        ""
    )
    assert_eq(enviados(tela), "ProjectCreate")
end

--- num ambiente o nome vira "loja (infra)": não é o reservado
function test_infra__ambiente_pode_se_chamar_infra()
    local tela = nova()
    tela:eval([[
        require("infra/screen_stores").explorer.set {
            explorer_new_environment_of = "p_loja",
        }
        require("handlers/shell/explorer_actions").type_project_name("infra")
    ]])
    assert_eq(
        tela:eval([[
            local Stores = require("infra/screen_stores")
            return Stores.explorer.explorer_new_project_problem
        ]]),
        ""
    )
end

--- renomear para "Infra" é recusado antes de ir ao daemon
function test_infra__renomear_para_o_nome_reservado()
    local tela = nova()
    tela:eval([[
        local Edit = require("handlers/shell/explorer_edit")
        local no = require("handlers/shell/explorer").find("project", "p_loja")
        Edit.start_rename(no.path)
        Edit.type_name("Infra")
        Edit.commit_rename()
    ]])
    assert_eq(enviados(tela), "")
end
