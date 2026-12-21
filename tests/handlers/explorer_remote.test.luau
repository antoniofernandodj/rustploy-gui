--!nonstrict
-- As Propriedades de um projeto ou serviço de OUTRO servidor
-- (handlers/shell/explorer_remote.luau): variáveis e secrets só para ler,
-- com caixas de marcar; o valor de um secret nunca vem; "Importar…" leva a
-- origem e o marcado ao assistente.

local component = require("stores_de_tela").wrap(component)

local function nova()
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:set("screen", "shell")
    tela:set("view", "explorer")
    tela:eval([[
        local RemoteNetwork = require("domain/remote_network")
        local State = require("infra/state")
        -- o que a pasta Rede já buscou do servidor "srv"
        RemoteNetwork.contents().srv = json.decode(json.encode {
            projects = { {
                id = "rp",
                name = "loja",
                env_vars = {
                    { key = "APP_ENV", value = { Plain = "production" } },
                    { key = "DB_URL", value = { Secret = "DB_PASS" } },
                },
            } },
            services = { rp = { {
                id = "rs",
                spec = { name = "api", env_vars = {
                    { key = "MODE", value = { Plain = "x" } },
                } },
            } } },
            error = "",
        })
        State.api = {
            rpc_checked = function(_, command)
                if type(command) == "table"
                    and next(command) == "RemoteRpc"
                then
                    return true, { SecretNames = { "B", "A" } }
                end
                return true, {}
            end,
            rpc = function()
                return false, "sem snapshot no teste"
            end,
        }
    ]])
    return tela
end

local function no(path, kind, ref)
    return string.format(
        [[return { path = %q, kind = %q, ref = %q, name = "n",
            type_label = "t", server_ref = "srv", children = {} }]],
        path,
        kind,
        ref
    )
end

local function campo(tela, nome)
    local valor = tela:eval(
        "return json.encode(require('infra/screen_stores').explorer."
            .. nome .. ")"
    )
    return json.decode(valor)
end

function test_projeto_remoto_lista_variaveis_e_secrets()
    local tela = nova()
    tela:eval(
        "local N = " .. "(function() " .. no("rp", "remote_project", "rp")
            .. " end)() "
            .. "require('handlers/shell/explorer_remote').open_properties(N)"
    )
    assert_eq(campo(tela, "explorer_remote_properties"), "rp")
    assert_eq(#campo(tela, "explorer_remote_vars"), 2)
    assert_eq(
        campo(tela, "explorer_remote_vars")[2].value_label,
        "secret: DB_PASS"
    )
    -- ordenados, sem valor
    assert_eq(campo(tela, "explorer_remote_secrets")[1].name, "A")
    assert_eq(campo(tela, "explorer_remote_secrets_empty"), false)
end

function test_marcar_e_importar_leva_origem_e_marcado()
    local tela = nova()
    tela:eval(
        "local N = (function() " .. no("rp", "remote_project", "rp")
            .. " end)() local R = require('handlers/shell/explorer_remote') "
            .. "R.open_properties(N) R.toggle_variable('DB_URL', true) "
            .. "R.toggle_secret('A', true) R.import_from_properties(N)"
    )
    assert_eq(campo(tela, "explorer_remote_properties"), "")
    assert_eq(campo(tela, "explorer_import"), true)
    local seed = json.decode(campo(tela, "explorer_import_seed"))
    assert_eq(seed.server_id, "srv")
    assert_eq(seed.project_id, "rp")
    assert_eq(seed.variables[1], "DB_URL")
    assert_eq(seed.secrets[1], "A")
end
