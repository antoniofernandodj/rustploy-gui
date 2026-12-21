--!nonstrict
-- As contas do "Importar de outro servidor" (domain/remote_env_import).
local Import = require("domain/remote_env_import")

local function plano()
    return {
        variables = {
            { key = "PORT", value = { Plain = "80" }, here = "absent" },
            {
                key = "DB",
                value = { Secret = "DB_PASS" },
                here = "different",
            },
            { key = "FOO", value = { Plain = "1" }, here = "same" },
        },
        secrets = {
            {
                name = "DB_PASS",
                source_scope = "project",
                exists_here = false,
            },
            {
                name = "API_KEY",
                source_scope = "service",
                exists_here = true,
            },
        },
    }
end

--- o valor aparece como texto ou como "secret: NOME"
function test_linhas__valor_em_texto_ou_secret()
    local rows = Import.variable_rows(plano())
    assert_eq(rows[1].value_label, "80")
    assert_eq(rows[2].value_label, "secret: DB_PASS")
    assert_eq(rows[2].secret, "DB_PASS")
    assert_eq(rows[1].here_label, "")
    assert_true(rows[3].here_label ~= "")
end

--- marcar a variável que aponta para um secret marca o secret junto
function test_marcar__variavel_leva_o_secret()
    local variables = Import.variable_rows(plano())
    local secrets = Import.secret_rows(plano())
    Import.toggle_variable(variables, secrets, "DB", true)
    assert_eq(table.concat(Import.chosen_keys(variables), ","), "DB")
    assert_eq(table.concat(Import.chosen_secrets(secrets), ","), "DB_PASS")
    -- Desmarcar a variável não tira o secret.
    Import.toggle_variable(variables, secrets, "DB", false)
    assert_eq(#Import.chosen_keys(variables), 0)
    assert_eq(#Import.chosen_secrets(secrets), 1)
end

--- só pede confirmação de substituir quando algo escolhido já existe
function test_substituir__so_quando_ha_conflito()
    local variables = Import.variable_rows(plano())
    local secrets = Import.secret_rows(plano())
    Import.toggle_variable(variables, secrets, "PORT", true)
    Import.toggle_variable(variables, secrets, "FOO", true)
    assert_false(Import.would_replace(variables, secrets))
    Import.toggle_secret(secrets, "API_KEY", true)
    assert_true(Import.would_replace(variables, secrets))
    Import.toggle_all(variables, secrets, false)
    Import.toggle_variable(variables, secrets, "DB", true)
    assert_true(Import.would_replace(variables, secrets))
end

--- a origem leva o servidor; o destino daqui e o projeto inteiro não levam
function test_local__campos_vazios_nao_vao()
    local origem = Import.location("srv_1", "p1", "s1")
    assert_eq(origem.remote_server_id, "srv_1")
    assert_eq(origem.service_id, "s1")
    local destino = Import.location(nil, "p2", nil)
    assert_eq(destino.remote_server_id, nil)
    assert_eq(destino.service_id, nil)
    assert_eq(Import.location("", "p2", "").service_id, nil)
end

--- o resumo conta as falhas e mostra a causa
function test_resumo__conta_falhas()
    local lines, failed = Import.result_lines({
        { kind = "secret", name = "DB_PASS", outcome = "imported" },
        {
            kind = "variable",
            name = "DB",
            outcome = "failed",
            error = "sem o secret",
        },
    })
    assert_eq(failed, 1)
    assert_eq(#lines, 2)
    assert_true(string.find(lines[2], "sem o secret", 1, true) ~= nil)
end
