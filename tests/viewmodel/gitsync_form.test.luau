--!nonstrict
-- Settings → Git sync: a conta traz os repositórios, o repositório escolhido
-- traz as branches, e nada disso é digitado
-- (views/home/settings/gitsync_form/gitsync_form.vm.luau).

local component = require("stores_de_tela").wrap(component)

local function tela_sync(gravado)
    local tela = component("views/app.gv", { access_key = "x" })
    tela:call("init")
    tela:eval([[
        local State = require("infra/state")
        State.enviado = ""
        State.api = {
            rpc = function(_, comando)
                if type(comando) ~= "table" then
                    return false, "fora do teste"
                end
                if comando.GitRepoList then
                    return true, {
                        GitRepos = {
                            {
                                id = "1",
                                full_name = "time/loja",
                                clone_url = "https://g.com/time/loja.git",
                                default_branch = "trunk",
                            },
                            {
                                id = "2",
                                full_name = "time/estado",
                                clone_url = "https://g.com/time/estado.git",
                                default_branch = "main",
                            },
                        },
                    }
                end
                if comando.GitBranchList then
                    return true, {
                        GitBranches = {
                            { name = "main" },
                            { name = "trunk" },
                        },
                    }
                end
                return false, "fora do teste"
            end,
            rpc_checked = function(_, comando)
                State.enviado = json.encode(comando)
                return true, "Ok"
            end,
        }
        require("infra/screen_stores").state_git.set {
            state_git_form_mode = "sync",
            state_git_form_remote = "]] .. (gravado or "") .. [[",
            state_git_form_branch = "prod",
            state_git_form_provider_id = "gp",
        }
    ]])
    for k, v in
        { screen = "shell", view = "settings", settings_tab = "gitsync" }
    do
        tela:set(k, v)
    end
    return tela, tela:vm("GitSyncForm")
end

local function enviado(tela)
    return tela:eval([[ return require("infra/state").enviado ]])
end

--- o repositório gravado aparece pelo nome, e a branch gravada continua, mesmo
--- fora da lista da conta
function test_o_que_estava_gravado_continua()
    local tela, vm = tela_sync("https://g.com/time/estado.git")
    assert_eq(vm:get("repo_query"), "time/estado")
    assert_eq(vm:get("branch"), "prod")
    assert_eq(vm:get("branches")[1].name, "prod")
    vm:call("save")
    assert_has(enviado(tela), "time/estado.git")
    assert_has(enviado(tela), '"branch":"prod"')
end

--- escolher outro repositório traz as branches dele, na branch padrão
function test_escolher_repositorio_traz_as_branches()
    local tela, vm = tela_sync("https://g.com/time/estado.git")
    vm:call("pick_repo", "time/loja")
    assert_eq(vm:get("branch"), "trunk")
    vm:call("save")
    assert_has(enviado(tela), "time/loja.git")
    assert_has(enviado(tela), '"branch":"trunk"')
end

--- texto digitado que não virou escolha não é gravado
function test_so_digitar_nao_vale()
    local tela, vm = tela_sync("https://g.com/time/estado.git")
    vm:set("repo_query", "time/loj")
    vm:call("save")
    assert_eq(enviado(tela), "")
    assert_eq(tela:toasts()[1].message, "Pick a repository from the list.")
end
