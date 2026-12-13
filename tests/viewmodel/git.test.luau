--!nonstrict
-- Settings → Git pelo ViewModel (views/home/settings/git/git.vm.luau): o
-- formulário de conexão é da aba, o provedor muda os textos e a redirect URI,
-- e a conta só é criada com os campos que o modo pede. O `State.api` é um
-- falso injetado.

local component = require("stores_de_tela").wrap(component)
local function tela_git()
    local tela = component("views/app.gv", { access_key = "x" })
    tela:call("init")
    for k, v in
        {
            screen = "shell",
            view = "settings",
            settings_tab = "git",
            gitea_count = 0,
            server_settings_public_base = "https://rp.example.com",
        }
    do
        tela:set(k, v)
    end
    tela:eval([[
        local State = require("infra/state")
        State.enviados = {}
        State.api = {
            rpc = function(_, command)
                if type(command) == "table" and command.GitProviderCreate then
                    table.insert(
                        State.enviados,
                        json.encode(command.GitProviderCreate)
                    )
                    return true, { GitProviderInfo = { id = "gp_1" } }
                end
                if type(command) == "table" and command.GitOAuthStart then
                    return true, { OAuthUrl = "https://git.example.com/auth" }
                end
                if command == "GitProviderList" then
                    return true, { GitProviders = {} }
                end
                return false, "fora do teste"
            end,
        }
    ]])
    return tela
end

local function aba(tela)
    return tela:vm("SettingsGitTab")
end

local function enviados(tela)
    return json.decode(tela:eval([[
        return json.encode(require("infra/state").enviados)
    ]]))
end

function test_o_formulario_nasce_em_gitea_com_oauth()
    local vm = aba(tela_git())
    assert_eq(vm:get("kind"), "gitea")
    assert_eq(vm:get("mode"), "oauth")
    assert_eq(vm:get("is_github"), false)
end

function test_a_redirect_uri_segue_o_provedor()
    local vm = aba(tela_git())
    assert_eq(
        vm:get("redirect"),
        "https://rp.example.com/oauth/gitea/callback"
    )
    vm:call("pick_kind", "github")
    assert_eq(
        vm:get("redirect"),
        "https://rp.example.com/oauth/github/callback"
    )
    assert_eq(vm:get("is_github"), true)
end

function test_escolher_github_nomeia_a_conta_sem_pisar_o_que_foi_digitado()
    local vm = aba(tela_git())
    vm:call("pick_kind", "github")
    assert_eq(vm:get("name"), "GitHub")
    vm:set("name", "minha")
    vm:call("pick_kind", "gitea")
    vm:call("pick_kind", "github")
    assert_eq(vm:get("name"), "minha")
end

function test_gitea_sem_base_url_nao_envia()
    local tela = tela_git()
    local vm = aba(tela)
    vm:set("client_id", "id")
    vm:set("client_secret", "segredo")
    vm:call("connect")
    assert_eq(#enviados(tela), 0)
    assert_eq(vm:get("message"), "enter the Gitea Base URL")
end

function test_oauth_sem_credenciais_nao_envia()
    local tela = tela_git()
    local vm = aba(tela)
    vm:set("base_url", "https://git.example.com")
    vm:call("connect")
    assert_eq(#enviados(tela), 0)
    assert_eq(vm:get("message"), "Client ID and Client Secret are required")
end

function test_oauth_cria_a_conta_guarda_a_url_e_limpa_o_formulario()
    local tela = tela_git()
    local vm = aba(tela)
    vm:set("base_url", "https://git.example.com")
    vm:set("client_id", "id")
    vm:set("client_secret", "segredo")
    vm:call("connect")
    local criados = enviados(tela)
    assert_eq(#criados, 1)
    assert_true(string.find(criados[1], '"auth_mode":"OAuth"', 1, true) ~= nil)
    assert_eq(vm:get("oauth_url"), "https://git.example.com/auth")
    assert_eq(vm:get("client_secret"), "")
    assert_eq(vm:get("base_url"), "")
    -- o botão de autorizar abre a URL guardada
    local botao = tela:find({
        kind = "button",
        text = "Open authorization in the browser",
    })
    assert_not_nil(botao)
    local acao = tostring(botao.attrs.on_click)
    assert_true(
        string.find(acao, "open:https://git.example.com/auth", 1, true) ~= nil,
        "o botão não abre a URL guardada: " .. acao
    )
end

function test_pat_do_github_usa_o_github_com_por_padrao()
    local tela = tela_git()
    local vm = aba(tela)
    vm:call("pick_kind", "github")
    vm:set("mode", "pat")
    vm:set("pat", "ghp_x")
    vm:call("connect")
    local criados = enviados(tela)
    assert_eq(#criados, 1)
    assert_true(string.find(criados[1], "https://github.com", 1, true) ~= nil)
    assert_true(string.find(criados[1], '"auth_mode":"Pat"', 1, true) ~= nil)
    assert_eq(vm:get("pat"), "")
end

local function tem_trecho(tela, trecho)
    for _, t in tela:texts() do
        if string.find(t, trecho, 1, true) then
            return true
        end
    end
    return false
end

function test_o_texto_do_token_segue_o_provedor()
    local tela = tela_git()
    local vm = aba(tela)
    vm:set("mode", "pat")
    vm:call("pick_kind", "github")
    assert_true(tem_trecho(tela, "On GitHub:"))
    assert_false(tem_trecho(tela, "On Gitea:"))
    vm:call("pick_kind", "gitea")
    assert_true(tem_trecho(tela, "On Gitea:"))
    assert_false(tem_trecho(tela, "On GitHub:"))
end
