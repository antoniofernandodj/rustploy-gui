--!nonstrict
-- Sessão e login (handlers/shell/connection.luau). Nada aqui conecta de
-- verdade nem grava o `storage`: forget_server e o caminho de sucesso do
-- connect gravam a lista de servidores salvos da MÁQUINA, e um teste não pode
-- apagar a sua.
--
-- O login lembrado vem do `storage`, então todo teste que roda o `init` semeia
-- um `access_key` próprio — senão o pré-preenchimento dependeria de quem roda.

local component = require("stores_de_tela").wrap(component)
local AccessKey = require("domain/access_key")

local CHAVE = AccessKey.encode("https://zz-teste.invalid:1", "tok")

-- campos que a sessão guarda fora dos stores (`State.session`)
local function sessao(tela, campo)
    return tela:eval(`return tostring(require("infra/state").session.{campo})`)
end

local function nova(ctx_inicial)
    local semente = { access_key = CHAVE }
    for k, v in ctx_inicial or {} do
        semente[k] = v
    end
    local tela = component("views/app.gv", semente)
    tela:call("init")
    return tela
end

--- a janela nasce no login, na área de trabalho, desconectada
function test_init__a_janela_nasce_no_login_na_area_de_trabalho()
    local tela = nova()
    assert_eq(tela:get("screen"), "login")
    assert_eq(tela:get("view"), "desktop")
    assert_eq(sessao(tela, "connected"), "false")
    assert_eq(tela:get("status_line"), "ready to connect")

    assert_eq(tela:get("error"), "")
end

--- o init não pisa no que já estava no contexto
function test_init__o_init_nao_pisa_no_que_ja_estava_no_contexto()
    local tela = nova({
        view = "runtime",
        menu = false,
        search = "api",
        status_line = "x",
    })
    assert_eq(tela:get("view"), "runtime")
    assert_eq(tela:get("search"), "api")
    assert_eq(tela:get("status_line"), "x")
end

--- as listas nascem como [] e não nil (o for-each não pode ler literal)
function test_init__as_listas_nascem_como_e_nao_nil_o_for_each_nao_pode_ler()
    local tela = nova()
    for _, chave in
        {
            "deployments",
            "running",
        }
    do
        assert_eq(tela:get(chave), "[]")
    end
end

--- os contadores nascem … e não 0: 0 afirmaria vazio antes do primeiro
--- snapshot
function test_init__os_contadores_nascem_e_nao_0_0_afirmaria_vazio_antes_do()
    local tela = nova()
    for _, chave in
        {
            "services_count",
            "jobs_count",
            "runtime_images_count",
            "deploy_engine_total_24h",
        }
    do
        assert_eq(tela:get(chave), "…")
    end
    assert_eq(tela:get("data_loading"), "true")
end

--- o contador já publicado não é trocado por …
function test_init__o_contador_ja_publicado_nao_e_trocado_por()
    local tela = nova({ jobs_count = 7 })
    assert_eq(tela:get("jobs_count"), "7")
end

--- a coleção fixa que ainda é global (dias da semana) é JSON de {id,label}; as
--- demais são `state` do ViewModel de cada tela
function test_init__os_dias_da_semana_sao_json_de_id_label()
    local itens = json.decode(nova():get("weekdays") or "")
    assert_eq(#itens, 7)
    for _, item in itens do
        assert_eq(type(item.id), "string")
        assert_eq(type(item.label), "string")
    end
end

--- o init aponta o servidor da chave semeada
function test_init__o_init_aponta_o_servidor_da_chave_semeada()
    local tela = nova()
    assert_eq(tela:vm("Login"):get("target"), "connects to zz-teste.invalid:1")
end

--- digitar uma chave válida mostra o servidor e limpa o erro
function test_campo_do_token__digitar_uma_chave_valida_mostra_o_servidor_e()
    local tela = nova()
    local login = tela:vm("Login")
    login:set("token_error", "velho")
    login:call(
        "type_token",
        AccessKey.encode("https://outro.invalid:9797", "t")
    )
    assert_eq(login:get("target"), "connects to outro.invalid:9797")
    assert_eq(login:get("token_error"), "")
end

--- uma chave inválida não mostra servidor nenhum
function test_campo_do_token__uma_chave_invalida_nao_mostra_servidor_nenhum()
    local tela = nova()
    local login = tela:vm("Login")
    login:call("type_token", "isso-nao-e-base64!!")
    assert_eq(login:get("target"), "")
    assert_eq(login:get("token"), "isso-nao-e-base64!!")
end

--- escolher um servidor salvo preenche o campo do mesmo jeito
function test_campo_do_token__escolher_um_servidor_salvo_preenche_o_campo_do()
    local tela = nova()
    local chave = AccessKey.encode("https://salvo.invalid:1", "t")
    local login = tela:vm("Login")
    login:call("type_token", chave)
    assert_eq(login:get("token"), chave)
    assert_eq(login:get("target"), "connects to salvo.invalid:1")
end

--- a lista de servidores salvos é um array JSON
function test_campo_do_token__a_lista_de_servidores_salvos_e_um_array_json()
    local tela = nova()
    assert_eq(
        type(json.decode(tela:vm("Login"):get("saved_servers") or "null")),
        "table"
    )
end

--- sem servidor salvo, nem o rótulo nem o botão "Esquecer" aparecem
function test_servidores_salvos__so_aparecem_quando_ha_algum()
    local tela = nova()
    local login = tela:vm("Login")
    login:set("saved_servers", "[]")
    assert_eq(#tela:find_all({ class = "login__forget" }), 0)
    assert_eq(table.find(tela:texts(), "saved servers"), nil)

    login:set("saved_servers", '[{"label":"salvo:1","value":"t"}]')
    assert_eq(#tela:find_all({ class = "login__forget" }), 1)
    assert_true(table.find(tela:texts(), "saved servers") ~= nil)
end

--- sem token pede para colar
function test_connect_so_o_que_falha_antes_da_rede__sem_token_pede_para_colar()
    local tela = nova()
    local login = tela:vm("Login")
    login:set("token", "")
    login:call("submit")
    assert_has(login:get("token_error"), "paste the connection token")
    assert_eq(tela:get("screen"), "login")
    assert_eq(sessao(tela, "connected"), "false")
end

--- o token da API no lugar do de conexão é explicado
function test_connect_so_o_que_falha_antes_da_rede__o_token_da_api_no_lugar()
    local tela = nova()
    local login = tela:vm("Login")
    login:set("token", "0123456789abcdef0123456789abcdef")
    login:call("submit")
    assert_has(login:get("token_error"), "not a connection token")
    assert_eq(tela:get("screen"), "login")
end

--- chave corrompida avisa e não muda de tela
function test_connect_so_o_que_falha_antes_da_rede__chave_corrompida_avisa_e()
    local tela = nova()
    local login = tela:vm("Login")
    login:set("token", "!!!!")
    login:call("submit")
    assert_has(login:get("token_error"), "corrupted")
    assert_nil(tela:get("api_token"))
end

--- apaga o contexto da sessão e volta ao login
function test_disconnect__apaga_o_contexto_da_sessao_e_volta_ao_login()
    local tela = nova()
    tela:set("api_token", "segredo")
    tela:set("api_url", "https://x")
    tela:set("running", '[{"p":1}]')
    tela:set("projeto_aberto", "loja")
    tela:set("screen", "shell")
    tela:eval([[ require("infra/state").session.connected = true ]])
    tela:eval([[ require("handlers/shell/connection").disconnect() ]])
    assert_eq(tela:get("screen"), "login")
    assert_eq(sessao(tela, "connected"), "false")
    assert_eq(tela:get("status_line"), "disconnected")
    assert_nil(tela:get("api_token"))
    assert_nil(tela:get("api_url"))
    assert_nil(tela:get("projeto_aberto"))
end

--- não enumera chaves: o init semeia os defaults de novo, como no boot
function test_disconnect__nao_enumera_chaves_o_init_semeia_os_defaults_de()
    local tela = nova()
    tela:set("view", "runtime")
    tela:set("chave_de_uma_tela_nova", "x")
    tela:set("screen", "shell")
    tela:eval([[ require("handlers/shell/connection").disconnect() ]])
    assert_eq(tela:get("view"), "desktop")
    assert_nil(tela:get("chave_de_uma_tela_nova"))
    assert_eq(tela:get("deployments"), "[]")
    assert_eq(tela:get("jobs_count"), "…")
end

--- "Esquecer este servidor" pede confirmação: recusar não apaga nada (o
--- caminho que confirma não é testado aqui porque gravaria o storage da
--- máquina)
function test_forget_server__recusar_a_confirmacao_nao_apaga()
    local tela = nova()
    tela:vm("Login"):call("forget")
    tela:answer(false)
    assert_eq(tela:vm("Login"):get("token"), CHAVE)
end

--- depois de desconectar, o login volta com o token lembrado e o servidor
--- dele (o `init` do ViewModel roda de novo; antes ele voltava vazio)
function test_disconnect__o_login_volta_preenchido()
    local tela = nova()
    tela:vm("Login"):call("type_token", "rascunho")
    tela:set("screen", "shell")
    tela:eval([[ require("handlers/shell/connection").disconnect() ]])
    local login = tela:vm("Login")
    assert_eq(login:get("token"), CHAVE)
    assert_has(login:get("target"), "zz-teste.invalid:1")
end
