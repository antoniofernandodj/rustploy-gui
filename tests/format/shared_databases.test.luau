--!nonstrict
-- Banco compartilhado do lado de quem usa (aba Databases num serviço comum):
-- docs/plano-banco-compartilhado-nas-duas-pontas.md no agregador.
local SD = require("presentation/service_detail")

local function par(id, nome, projeto, proj_nome, extras)
    local spec = { name = nome, project_id = projeto, links = {} }
    for k, v in extras or {} do
        spec[k] = v
    end
    return { svc = { id = id, spec = spec }, proj = proj_nome }
end

local pares = {
    par(
        "svc_pg",
        "pg-central",
        "prj_infra",
        "infra",
        { shared = {}, product = "postgres" }
    ),
    par("svc_api", "rdo-api", "prj_rdo", "rdo-itemize"),
    par("svc_web", "rdo-web", "prj_rdo", "rdo-itemize"),
}

--- só servidores compartilhados entram no <select>, com o projeto de onde vêm
function test_banco_compartilhado__opcoes_sao_os_servidores()
    local opcoes = SD.shared_server_options("svc_api", pares)
    assert_eq(#opcoes, 1)
    assert_eq(opcoes[1].id, "svc_pg")
    assert_eq(opcoes[1].name, "pg-central · infra")
    -- o próprio servidor não se oferece a si mesmo
    assert_eq(#SD.shared_server_options("svc_pg", pares), 0)
end

--- só os databases do projeto do serviço, com o servidor de origem e os
--- limites em texto
function test_banco_compartilhado__linhas_do_projeto()
    local databases = {
        {
            id = "mdb_1",
            server_service_id = "svc_pg",
            project_id = "prj_rdo",
            name = "rdo_itemize",
            env_var = "URL_BANCO_DADOS",
            connection_url = "postgresql://rdo_itemize:pw@rp-shared-x:5432/"
                .. "rdo_itemize",
            connection_limit = 10,
        },
        {
            id = "mdb_2",
            server_service_id = "svc_pg",
            project_id = "prj_gestao",
            name = "gestao",
            env_var = "DATABASE_URL",
            connection_url = "postgresql://gestao:pw@rp-shared-x:5432/gestao",
        },
    }
    local linhas = SD.consumer_database_rows("prj_rdo", databases, pares)
    assert_eq(#linhas, 1)
    assert_eq(linhas[1].name, "rdo_itemize")
    assert_eq(linhas[1].server, "pg-central · infra")
    assert_eq(linhas[1].env_var, "URL_BANCO_DADOS")
    assert_eq(linhas[1].limit, "10")
    assert_eq(linhas[1].timeout, "")
end

--- servidor que não está no snapshot aparece pelo id (não some)
function test_banco_compartilhado__servidor_desconhecido_pelo_id()
    assert_eq(SD.shared_server_label("svc_x", pares), "svc_x")
end
