--!nonstrict
-- Os textos da rede entre servidores (docs/plano-rede-entre-servidores.md):
-- o endereço de um remote link e as variáveis que ele entrega no deploy.
local Presentation = require("presentation/remote_network")

local function link(extras)
    local base = {
        remote_server_id = "rs_b",
        remote_project_id = "rp_1",
        remote_service_id = "rsv_z",
        remote_service_name = "service-z",
        env_prefix = "SERVICE_Z",
        secret_name = "SERVICE_Z_API_KEY",
        endpoint = {
            kind = "HttpsDomain",
            host = "z.exemplo.com",
            port = 443,
        },
    }
    for k, v in extras or {} do
        base[k] = v
    end
    return base
end

--- a porta padrão do esquema some; a outra aparece
function test_rede__endereco()
    assert_eq(
        Presentation.endpoint_label(link().endpoint),
        "https://z.exemplo.com"
    )
    assert_eq(
        Presentation.endpoint_label {
            kind = "PlainHostPort",
            host = "10.0.0.5",
            port = 8080,
        },
        "http://10.0.0.5:8080"
    )
    assert_eq(Presentation.endpoint_label(nil), "")
end

--- prefixo + sufixo; sem secret não há _API_KEY; um nome vazio em
--- env_names não entrega
function test_rede__variaveis()
    local names = Presentation.env_names(link())
    assert_eq(
        table.concat(names, ","),
        "SERVICE_Z_URL,SERVICE_Z_HOST,SERVICE_Z_PORT,SERVICE_Z_API_KEY"
    )
    local sem_chave = Presentation.env_names(link {
        secret_name = "",
        env_names = { HOST = "", URL = "Z_ENDERECO" },
    })
    assert_eq(table.concat(sem_chave, ","), "Z_ENDERECO,SERVICE_Z_PORT")
end

--- a linha da lista mostra o servidor pelo nome cadastrado e a impressão
--- digital, nunca o valor
function test_rede__linha_do_remote_link()
    local rows = Presentation.link_rows(
        { link { last_fingerprint = "sha256:abcd" } },
        { { id = "rs_b", name = "servidor-b" } }
    )
    assert_eq(rows[1].title, "service-z @ servidor-b")
    assert_eq(rows[1].endpoint, "https://z.exemplo.com")
    assert_eq(rows[1].key, "rs_b|rsv_z")
    -- o texto passa pelo i18n: só o nome e a impressão são conferidos
    assert_true(
        string.find(
            rows[1].secret,
            "SERVICE_Z_API_KEY · sha256:abcd",
            1,
            true
        ) ~= nil
    )
end
