--!nonstrict
-- Levar um item da Infra a um projeto: quem aceita, o diálogo de cada tipo, o
-- que vai ao daemon e o menu do atalho que aparece depois.

local component = require("stores_de_tela").wrap(component)

local LOJA = "projects/p:p_loja"
local PG = "infra/c:Database/i:s_pg"
local REDIS = "infra/c:Database/i:s_redis"
local ATALHO = LOJA .. "/l:s_pg"

local function nova()
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:set("screen", "shell")
    tela:set("view", "explorer")
    tela:eval([[
        local State = require("infra/state")
        State.enviados = {}
        State.snap = {
            projects = {
                { id = "p_loja", name = "Loja Nova" },
                { id = "p_blog", name = "blog" },
            },
            services = {},
            jobs = {},
        }
        State.jobs_by_id = {}
        local function item(id, nome, tipo, extras)
            local out = {
                service_id = id, name = nome, product = nome,
                category = "Database", status = "Running",
                project_id = "p_infra", project_ids = {}, resources = {},
                resource_kind = tipo,
            }
            for chave, valor in extras or {} do
                out[chave] = valor
            end
            return out
        end
        State.infra = {
            item("s_pg", "pg", "Database", {
                project_ids = { "p_blog" },
                resources = { {
                    id = "d_blog", name = "blog", project_id = "p_blog",
                    env_var = "DATABASE_URL", deliver = false,
                } },
            }),
            item("s_redis", "redis", "Instance", {
                project_ids = { "p_blog" },
            }),
        }
        require("domain/infra_store").set_items(State.infra)
        State.api = {
            fetch = require("infra/net/api").fetch,
            rpc_checked = function(_self, comando)
                if comando == "InfraList" then
                    return true, { Infra = State.infra }
                end
                table.insert(State.enviados, json.encode(comando))
                if State.recusa then
                    return false, State.recusa
                end
                return true, {}
            end,
            rpc = function(_self, comando)
                if comando == "InfraList" then
                    return true, { Infra = State.infra }
                end
                return false, "sem daemon no teste"
            end,
        }
        require("handlers/shell/explorer").publish()
    ]])
    return tela
end

local function solta(tela, origem, destino)
    tela:eval(
        string.format(
            "require('handlers/shell/explorer_grant').drop(%q, %q)",
            destino,
            origem
        )
    )
end

local function campo(tela, nome)
    return tela:eval(
        "return require('infra/screen_stores').explorer_grant." .. nome
    )
end

local function envia(tela, nome)
    tela:eval(string.format(
        [[
            require("handlers/shell/explorer_grant").submit({
                name = %q,
                options = {
                    env = "", limit = "20", timeout = "",
                    overwrite = false, skip_env = false,
                },
            })
        ]],
        nome
    ))
end

local function enviados(tela)
    local lista = tela:eval([[
        return json.encode(json.array(require("infra/state").enviados))
    ]])
    return json.decode(lista)
end

--- um banco solto num projeto abre o diálogo com o nome sugerido
function test_soltar__banco_no_projeto()
    local tela = nova()
    solta(tela, PG, LOJA)
    assert_true(campo(tela, "grant_is_open"))
    assert_eq(campo(tela, "grant_resource_kind"), "Database")
    assert_eq(campo(tela, "grant_project_name"), "Loja Nova")
    assert_eq(campo(tela, "grant_suggested_name"), "loja_nova")
    assert_eq(campo(tela, "grant_existing"), "")
end

--- destino ou origem que não serve não faz nada
function test_soltar__invalido()
    local tela = nova()
    solta(tela, PG, "infra")
    solta(tela, PG, "projects")
    solta(tela, LOJA, "projects/p:p_blog")
    assert_false(campo(tela, "grant_is_open"))
end

--- enviar com o nome em branco usa o sugerido, e o limite vai junto
function test_enviar__banco()
    local tela = nova()
    solta(tela, PG, LOJA)
    envia(tela, "")
    local pedido = json.decode(enviados(tela)[1]).ManagedDatabaseCreate
    assert_eq(pedido.name, "loja_nova")
    assert_eq(pedido.project_id, "p_loja")
    assert_eq(pedido.server_service_id, "s_pg")
    assert_eq(pedido.connection_limit, 20)
    assert_false(campo(tela, "grant_is_open"))
end

--- o nome errado ou repetido é barrado antes de enviar
function test_enviar__nome_invalido()
    local tela = nova()
    solta(tela, PG, LOJA)
    envia(tela, "Nome Ruim")
    assert_eq(#enviados(tela), 0)
    assert_ne(campo(tela, "grant_problem"), "")
    envia(tela, "blog")
    assert_eq(#enviados(tela), 0)
    assert_eq(
        campo(tela, "grant_problem"),
        "blog already exists on this server, owned by project blog."
    )
end

--- o erro do daemon aparece no diálogo, que continua aberto
function test_enviar__erro_do_daemon()
    local tela = nova()
    solta(tela, PG, LOJA)
    tela:eval([[ require("infra/state").recusa = "NotRunning: parado" ]])
    envia(tela, "loja")
    assert_true(campo(tela, "grant_is_open"))
    assert_false(campo(tela, "grant_is_busy"))
    assert_eq(campo(tela, "grant_problem"), "NotRunning: parado")
end

--- a instância inteira não leva nome; quem já tem acesso não o duplica
function test_enviar__instancia()
    local tela = nova()
    solta(tela, REDIS, LOJA)
    assert_true(campo(tela, "grant_can_create"))
    envia(tela, "")
    local pedido = json.decode(enviados(tela)[1]).SharedAccessGrant
    assert_eq(pedido.project_id, "p_loja")
    solta(tela, REDIS, "projects/p:p_blog")
    assert_false(campo(tela, "grant_can_create"))
    assert_ne(campo(tela, "grant_existing"), "")
end

local function com_atalho(tela)
    tela:eval([[
        local State = require("infra/state")
        local pg = State.infra[1]
        table.insert(pg.project_ids, "p_loja")
        table.insert(pg.resources, {
            id = "d_loja", name = "loja", project_id = "p_loja",
            env_var = "DATABASE_URL", deliver = false,
        })
        pg.running_by_project = { p_loja = { "api" } }
        require("handlers/shell/explorer").publish()
    ]])
end

local function menu(tela, acao)
    tela:eval(
        string.format(
            "require('handlers/shell/explorer').menu(%q, %q)",
            acao,
            ATALHO
        )
    )
end

--- o atalho sabe o que o projeto tem no item
function test_atalho__acesso_e_recurso()
    local tela = nova()
    com_atalho(tela)
    assert_eq(
        tela:eval(string.format(
            [[
                local no = require("handlers/shell/explorer").node(%q)
                return tostring(no.has_access) .. ":" .. no.detail
            ]],
            ATALHO
        )),
        "true:loja"
    )
end

--- remover o acesso e excluir o recurso perguntam antes
function test_atalho__remover_e_excluir()
    local tela = nova()
    com_atalho(tela)
    menu(tela, "revoke_access")
    tela:answer(false)
    assert_eq(#enviados(tela), 0)
    menu(tela, "revoke_access")
    tela:answer(true)
    assert_eq(
        json.decode(enviados(tela)[1]).SharedAccessRevoke.project_id,
        "p_loja"
    )
    menu(tela, "delete_resource")
    tela:answer(true)
    local todos = enviados(tela)
    assert_eq(json.decode(todos[#todos]).ManagedDatabaseDelete.id, "d_loja")
end
