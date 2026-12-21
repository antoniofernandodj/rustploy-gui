--!nonstrict
-- A lista da Infra (InfraList) acompanha o snapshot: um item excluído some do
-- projeto sem reconectar. E o "Infra" de antes da marca `infra_host` (o do
-- Chiquitos) também sai das listas quando só tem itens da Infra.

local component = require("stores_de_tela").wrap(component)

local function nova(com_servico_comum)
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:set("screen", "shell")
    tela:set("view", "explorer")
    local prefixo = if com_servico_comum == true
        then "local comum = true\n"
        else "local comum = false\n"
    tela:eval(prefixo .. [[
        local State = require("infra/state")
        local item = {
            id = "svc_pg",
            status = "Stopped",
            spec = {
                name = "pg",
                project_id = "p_velho",
                product = "postgres",
                shared = { infra = true },
                env_vars = {},
            },
        }
        local servicos = { { project_name = "Infra", service = item } }
        if comum then
            table.insert(servicos, {
                project_name = "Infra",
                service = {
                    id = "svc_app",
                    status = "Running",
                    spec = {
                        name = "app",
                        project_id = "p_velho",
                        env_vars = {},
                    },
                },
            })
        end
        State.teste = {
            infra_lists = 0,
            snapshot = {
                projects = {
                    { id = "p_loja", name = "loja" },
                    -- hospedeiro antigo: sem infra_host
                    { id = "p_velho", name = "Infra" },
                },
                services = servicos,
                jobs = {},
            },
            itens = {
                {
                    service_id = "svc_pg",
                    project_id = "p_velho",
                    name = "pg",
                    product = "postgres",
                    category = "Database",
                    resource_kind = "Database",
                    status = "Stopped",
                    project_ids = { "p_loja" },
                    resources = {},
                    running_by_project = {},
                },
            },
        }
        State.api = {
            fetch = function(_self, comando)
                return nil, "sem daemon no teste"
            end,
            rpc = function(_self, comando)
                if comando == "Snapshot" then
                    return true,
                        { Snapshot = json.encode(State.teste.snapshot) }
                end
                if comando == "InfraList" then
                    State.teste.infra_lists += 1
                    return true, { Infra = State.teste.itens }
                end
                return false, "sem daemon no teste"
            end,
            rpc_checked = function(_self, comando)
                return true, {}
            end,
        }
        require("presentation/infra_view").load()
        require("handlers/shell/stream").refresh_now()
        require("handlers/shell/explorer").publish()
    ]])
    return tela
end

local function projetos(tela)
    return tela:eval([[
        local nomes = {}
        for _, p in require("infra/state").snap.projects do
            table.insert(nomes, p.name)
        end
        return table.concat(nomes, ",")
    ]])
end

--- o "Infra" antigo, só com itens da Infra, sai das listas como o marcado
function test_infra__hospedeiro_sem_a_marca_nao_e_listado()
    assert_eq(projetos(nova()), "loja")
end

--- com um serviço comum dentro, o "Infra" antigo continua à vista
function test_infra__infra_com_servico_comum_continua_a_vista()
    assert_eq(projetos(nova(true)), "loja,Infra")
end

--- o item excluído sai da lista da Infra no próximo snapshot, sem reconectar
function test_infra__item_excluido_some_sem_reconectar()
    local tela = nova()
    local antes = tela:eval([[
        return #require("domain/infra_store").items()
    ]])
    assert_eq(antes, 1)
    tela:eval([[
        local State = require("infra/state")
        State.teste.snapshot.services = {}
        State.teste.itens = {}
        require("handlers/shell/stream").refresh_now()
    ]])
    assert_eq(
        tela:eval([[ return #require("domain/infra_store").items() ]]),
        0
    )
end

--- snapshot igual não busca a Infra de novo
function test_infra__snapshot_igual_nao_busca_a_infra()
    local tela = nova()
    local antes =
        tela:eval([[ return require("infra/state").teste.infra_lists ]])
    tela:eval([[ require("handlers/shell/stream").refresh_now() ]])
    assert_eq(
        tela:eval([[ return require("infra/state").teste.infra_lists ]]),
        antes
    )
end
