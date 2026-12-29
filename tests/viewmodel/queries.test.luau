--!nonstrict
-- As leituras em `queries`: carregando, erro com "tentar de novo" e o dado na
-- tela, sem rede.

local component = require("stores_de_tela").wrap(component)

local function abre(sementes, api)
    local tela = component("views/app.gv", { access_key = "x" })
    tela:call("init")
    tela:eval([[
        local State = require("infra/state")
        State.pedidos = {}
        State.api = {
            fetch = require("infra/net/api").fetch,
            rpc = function() return false, "sem rede" end,
            rpc_checked = function(_, command)
                table.insert(State.pedidos, command)
                ]] .. api .. [[
            end,
        }
    ]])
    for chave, valor in sementes do
        tela:set(chave, valor)
    end
    tela:render()
    return tela
end

local function textos(tela)
    tela:render()
    return table.concat(tela:texts(), "\n")
end

local EMAIL = { screen = "shell", view = "settings", settings_tab = "email" }

--- a falha aparece com o botão, e tentar de novo traz a lista
function test_destinatarios()
    local tela = abre(EMAIL, [[return false, "fora do ar"]])
    local vm = tela:vm("EmailRecipients")
    assert_eq(vm:get("recipients").status, "error")
    assert_has(textos(tela), "fora do ar")
    assert_has(table.concat(tela:buttons(), "\n"), "Try again")
    vm:resolve("recipients", {
        { id = "p1", name = "Eu", address = "eu@b.c" },
    })
    assert_has(textos(tela), "eu@b.c")
    vm:resolve("recipients", {})
    assert_false(string.find(textos(tela), "eu@b.c", 1, true))
end

--- editar um modelo lê a linha da consulta
function test_modelos()
    local tela = abre(
        EMAIL,
        [[return true, { NotificationTemplates = {
        { id = "t1", name = "Aviso", subject = "assunto", body = "corpo" },
    } }]]
    )
    local vm = tela:vm("EmailTemplates")
    assert_has(textos(tela), "Aviso")
    vm:call("edit", "t1")
    assert_eq(vm:get("subject"), "assunto")
    assert_eq(vm:get("is_editing"), true)
end

--- abrir um repositório busca as tags dele; voltar limpa a lista
function test_tags_do_registry()
    local tela = abre(
        { screen = "shell", view = "runtime", runtime_tab = "registry" },
        [[return true, { RegistryTags = {
            { tag = "v1", digest = "sha256:abc", size_bytes = 10 },
        } }]]
    )
    local vm = tela:vm("RuntimeRegistryTab")
    assert_eq(#vm:get("tags").data, 0)
    vm:call("registry_open_repo", "loja/api")
    assert_eq(vm:get("tags").data[1].tag, "v1")
    local visto = textos(tela)
    assert_has(visto, "loja/api — 1 tag(s)")
    assert_has(visto, "v1")
    vm:call("registry_close_repo")
    assert_eq(#vm:get("tags").data, 0)
end

--- a URL interna é a do daemon; a de outro serviço não vale, e na falha fica a
--- calculada do spec
function test_url_interna()
    local tela = abre(
        {
            screen = "shell",
            view = "service",
            tab = "connection",
            selected_service = "s1",
            service_spec = { name = "db", product = "postgres", port = 5432 },
        },
        [[return true, { ConnectionInfo = {
            internal_url = "postgres://daemon:5432" } }]]
    )
    local vm = tela:vm("ServiceConnectionTab")
    assert_eq(vm:get("internal_url"), "postgres://daemon:5432")
    vm:resolve("connection_info", {
        service_id = "outro",
        internal_url = "postgres://outro:5432",
    })
    assert_eq(vm:get("internal_url"), "")
    vm:reject("connection_info", "sem rede")
    assert_has(vm:get("internal_url"), "rp_db:5432")
end
