--!nonstrict
-- Linha de variável editável no lugar (handlers/projects/env_rows.luau + o
-- ViewModel components/env_row.vm.luau): chave e valor sem borda, "usar
-- secret" com lista, e nada grava sem OK + confirmação. O `State.api` é um
-- falso injetado na VM da tela com `tela:eval`; `confirm` suspende o handler e
-- `tela:answer(true | false)` o retoma.

local component = require("stores_de_tela").wrap(component)
local function nova()
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:set("selected_project_id", "prj_1")
    return tela
end

local LINHAS = '[{"key":"A","value":"1","kind":"plain","secret_name":""},'
    .. '{"key":"SENHA","value":"🔒 '
    .. 'secret:DB_PASS","kind":"secret","secret_name":"DB_PASS"}]'

-- Publica as linhas do projeto e os secrets que o select oferece (o que
-- stream.luau faz).
local function publica(tela, secrets)
    tela:eval([[
        local EnvRows = require("handlers/projects/env_rows")
        EnvRows.publish("project", ]] .. string.format("%q", LINHAS) .. [[)
        local opcoes = {}
        for _, nome in ipairs({ ]] .. (secrets or "") .. [[ }) do
            table.insert(opcoes, { name = nome, label = nome })
        end
        EnvRows.set_secret_options("project", opcoes)
    ]])
end

-- Um campo (`campo`) da linha publicada `n` (1 = A, 2 = SENHA).
local function linha(tela, n, campo)
    return tela:eval(string.format(
        [[
        local Screens = require("infra/screen_stores")
        local linhas = json.decode(Screens.project_env.project_env)
        return tostring(linhas[%d].%s)
    ]],
        n,
        campo
    ))
end

local function com_api(tela)
    tela:eval([[
        local State = require("infra/state")
        State.enviados = {}
        State.api = {
            rpc_checked = function(_self, comando)
                local nome = next(comando)
                table.insert(State.enviados, nome)
                State["ultimo_" .. nome] = comando[nome]
                return true, {}
            end,
            rpc = function() return false, "sem snapshot no teste" end,
        }
    ]])
end

local function enviados(tela)
    return tela:eval([[
        return table.concat(require("infra/state").enviados, ",")
    ]])
end

-- Abre a aba Variáveis do projeto com as linhas publicadas e devolve a VM da
-- linha `n` (1 = A, 2 = SENHA).
local function aba(tela, n)
    tela:set("screen", "shell")
    tela:set("view", "project_services")
    tela:set("project_loading", false)
    tela:set("project_tab", "env")
    return tela:vm("EnvRow", n)
end

--- a linha nasce com o que está gravado e sem alteração
function test_env_rows__a_linha_nasce_com_o_valor_gravado()
    local tela = nova()
    publica(tela, '"DB_PASS"')
    local a = aba(tela, 1)
    assert_eq(a:get("key"), "A")
    assert_eq(a:get("value"), "1")
    assert_eq(a:get("dirty"), false)
    assert_eq(a:get("use_secret"), false)
    -- a variável que aponta para um secret mostra a lista, com o secret
    -- escolhido
    local senha = aba(tela, 2)
    assert_eq(senha:get("use_secret"), true)
    assert_eq(senha:get("secret"), "DB_PASS")
end

--- digitar só muda o rascunho: aparece o OK, nada vai ao daemon
function test_env_rows__digitar_marca_a_linha_sem_gravar()
    local tela = nova()
    com_api(tela)
    publica(tela)
    local a = aba(tela, 1)
    a:set("key", "B")
    assert_eq(a:get("dirty"), true)
    assert_eq(enviados(tela), "")
end

--- o snapshot republica a lista sem apagar o que está sendo digitado
function test_env_rows__o_rascunho_sobrevive_ao_snapshot()
    local tela = nova()
    publica(tela)
    aba(tela, 1):set("value", "novo")
    publica(tela)
    local a = tela:vm("EnvRow", 1)
    assert_eq(a:get("value"), "novo")
    assert_eq(a:get("dirty"), true)
end

--- ✕ desfaz: volta ao gravado e o OK some
function test_env_rows__desfazer_volta_ao_gravado()
    local tela = nova()
    publica(tela)
    local a = aba(tela, 1)
    a:set("key", "B")
    a:call("undo")
    assert_eq(a:get("dirty"), false)
    assert_eq(a:get("key"), "A")
end

--- marcar "usar secret" troca o valor pela lista; desmarcar de novo não deixa
--- alteração
function test_env_rows__usar_secret_liga_e_desliga()
    local tela = nova()
    publica(tela, '"DB_PASS"')
    local a = aba(tela, 1)
    a:set("use_secret", true)
    assert_eq(a:get("dirty"), true)
    a:set("use_secret", false)
    assert_eq(a:get("dirty"), false)
end

--- um secret que a variável usa mas sumiu continua na lista, marcado
function test_env_rows__secret_sumido_fica_na_lista()
    local tela = nova()
    publica(tela, '"OUTRO"')
    local opcoes = json.decode(tela:eval([[
        local Screens = require("infra/screen_stores")
        return Screens.env_secret_options.project_env_secret_options
    ]]))
    assert_eq(#opcoes, 2)
    assert_eq(opcoes[#opcoes].name, "DB_PASS")
end

--- "usar secret" sem escolher um secret não grava nem pede confirmação
function test_env_rows__secret_sem_escolha_nao_grava()
    local tela = nova()
    com_api(tela)
    publica(tela, '"DB_PASS"')
    local a = aba(tela, 1)
    a:set("use_secret", true)
    a:call("save")
    assert_eq(enviados(tela), "")
    assert_eq(a:get("dirty"), true)
end

--- recusar a confirmação não manda nada e mantém o rascunho
function test_env_rows__recusar_a_confirmacao_mantem_o_rascunho()
    local tela = nova()
    com_api(tela)
    publica(tela)
    local a = aba(tela, 1)
    a:set("key", "B")
    a:call("save")
    a:answer(false)
    assert_eq(enviados(tela), "")
    assert_eq(a:get("dirty"), true)
end

--- confirmar grava o valor (pelo nome antigo) e depois a chave, e limpa o
--- rascunho
function test_env_rows__confirmar_grava_valor_e_depois_a_chave()
    local tela = nova()
    com_api(tela)
    publica(tela, '"DB_PASS"')
    local a = aba(tela, 1)
    a:set("key", "B")
    a:set("use_secret", true)
    a:set("secret", "DB_PASS")
    a:call("save")
    a:answer(true)
    assert_eq(enviados(tela), "EnvValueSet,EnvKeyRename")
    local r = json.decode(tela:eval([[
        local State = require("infra/state")
        return json.encode({
            chave_do_valor = State.ultimo_EnvValueSet.key,
            secret = State.ultimo_EnvValueSet.value.Secret,
            de = State.ultimo_EnvKeyRename.from,
            para = State.ultimo_EnvKeyRename.to,
        })
    ]]))
    assert_eq(r.chave_do_valor, "A")
    assert_eq(r.secret, "DB_PASS")
    assert_eq(r.de, "A")
    assert_eq(r.para, "B")
end

--- desmarcar "usar secret" numa variável secret grava um valor em claro
function test_env_rows__deixar_de_usar_secret_grava_valor_em_claro()
    local tela = nova()
    com_api(tela)
    publica(tela, '"DB_PASS"')
    local senha = aba(tela, 2)
    senha:set("use_secret", false)
    senha:set("value", "abc")
    senha:call("save")
    senha:answer(true)
    assert_eq(enviados(tela), "EnvValueSet")
    assert_eq(
        tela:eval([[
        return require("infra/state").ultimo_EnvValueSet.value.Plain
    ]]),
        "abc"
    )
end

-- ── envs de um job (job_env_core.luau, o painel da tela do job e da janela
-- Novo/Editar job) ──

-- Abre o job "job_1" (gatilho svc_1) com um daemon falso: os secrets do job
-- são J, os do serviço S e J, os do projeto P e S.
local function job(tela)
    tela:set("job_env_job_id", "job_1")
    tela:set("job_env_project_id", "prj_1")
    tela:eval([[
        local State = require("infra/state")
        State.enviados = {}
        local api = {
            rpc = function(_self, comando)
                if comando.JobList then
                    return true, { Jobs = { {
                        id = "job_1",
                        project_id = "prj_1",
                        name = "backup",
                        trigger_service_id = "svc_1",
                        env_vars = { { key = "A", value = { Plain = "1" } } },
                        env_comments = {},
                    } } }
                end
                local pedido = comando.SecretList
                if pedido.job_id then
                    return true, { SecretNames = { "J" } }
                end
                if pedido.service_id then
                    return true, { SecretNames = { "S", "J" } }
                end
                return true, { SecretNames = { "P", "S" } }
            end,
            rpc_checked = function(_self, comando)
                local nome = next(comando)
                table.insert(State.enviados, nome)
                State["ultimo_" .. nome] = comando[nome]
                return true, {}
            end,
        }
        local Core = require("handlers/jobs/job_env_core")
        Core.setup { api = api, project_id = "prj_1", job_id = "job_1" }
        Core.load()
    ]])
end

--- a lista do job traz os secrets dele, os do serviço gatilho e os do projeto,
--- sem repetir nome
function test_env_rows__job_lista_secrets_do_job_servico_e_projeto()
    local tela = nova()
    job(tela)
    local nomes = tela:eval([[
        local Screens = require("infra/screen_stores")
        local opcoes =
            json.decode(Screens.env_secret_options.job_env_secret_options)
        local nomes = {}
        for _, opcao in ipairs(opcoes) do
            table.insert(nomes, opcao.name)
        end
        return table.concat(nomes, ",")
    ]])
    assert_eq(nomes, "J,S,P")
end

--- no job, o OK pede confirmação e grava com o job_id
function test_env_rows__job_ok_grava_com_job_id()
    local tela = nova()
    job(tela)
    tela:set("screen", "shell")
    tela:set("view", "job")
    tela:set("job_tab", "env")
    tela:set("job_detail", json.encode({ { id = "job_1" } }))
    local a = tela:vm("EnvRow", 1)
    a:set("use_secret", true)
    a:set("secret", "S")
    a:call("save")
    assert_eq(enviados(tela), "")
    a:answer(true)
    assert_eq(enviados(tela), "EnvValueSet")
    local r = json.decode(tela:eval([[
        local State = require("infra/state")
        return json.encode({
            job = State.ultimo_EnvValueSet.job_id,
            secret = State.ultimo_EnvValueSet.value.Secret,
        })
    ]]))
    assert_eq(r.job, "job_1")
    assert_eq(r.secret, "S")
end

--- adicionar no job: "usar secret" grava a referência ao secret
--- escolhido
function test_env_rows__job_adicionar_com_secret()
    local tela = nova()
    job(tela)
    tela:eval(
        [[require("handlers/jobs/job_env_core").add_env("B", "P", true)]]
    )
    local ultima = tela:eval([[
        local vars = require("infra/state").ultimo_JobUpdate.env_vars
        local last = vars[#vars]
        return last.key .. "=" .. tostring(last.value.Secret)
    ]])
    assert_eq(ultima, "B=P")
end
