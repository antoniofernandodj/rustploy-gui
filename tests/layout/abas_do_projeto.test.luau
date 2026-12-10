--!nonstrict
-- As abas do projeto têm ÁREA (largura e altura) quando abertas.
--
-- O `tela:render()` só avalia a árvore; um nó que existe mas colapsa no
-- layout (largura ou altura zero) passa nele. Foi assim que as abas
-- Variáveis e Secrets ficaram vazias da app 0.1.92 à 0.1.96: o contador
-- "Secrets (2)" aparecia e a área da aba não (um `if =` na raiz do
-- componente da aba; ver docs/plano-abas-variaveis-secrets-vazias.md no
-- agregador). Este arquivo roda com o layout medido e estrito, que reprova
-- o colapso:
--
--     glacier test --layout --strict tests/layout
--
-- (`make test-gui-layout` no agregador; o `glacier test` sem flags só avalia.)

local component = require("stores_de_tela").wrap(component)
local function projeto()
    local tela = component("views/app.gv", { access_key = "x" })
    tela:call("init")
    tela:set("screen", "shell")
    tela:set("view", "project_services")
    for k, v in
        {
            project_loading = false,
            project_env_count = 2,
            project_env = {
                {
                    key = "APP_ENV",
                    key_display = "APP_ENV",
                    value = "development",
                    kind = "plain",
                },
                {
                    key = "PORT",
                    key_display = "PORT",
                    value = "8090",
                    kind = "plain",
                },
            },
            project_secrets_count = 2,
            project_secrets = {
                {
                    name = "JWT_SECRET",
                    name_display = "JWT_SECRET",
                    bind_name = "JWT_SECRET",
                    revealed = false,
                },
                {
                    name = "CERT_CHAVE_MESTRA",
                    name_display = "CERT_CHAVE_MESTRA",
                    bind_name = "CERT_CHAVE_MESTRA",
                    revealed = false,
                },
            },
            project_jobs_count = 0,
            project_jobs = json.array({}),
            project_jobs_grid = json.array({}),
        }
    do
        tela:set(k, v)
    end
    return tela
end

for _, aba in
    { "services", "env", "secrets", "jobs", "environments", "databases" }
do
    _G["test_aba_" .. aba .. "_tem_area"] = function()
        local tela = projeto()
        tela:set("project_tab", aba)
        assert_not_nil(tela:render())
    end
end
