--!strict
-- AddEnvForm: com on_toggle o motor não grava a caixa; quem grava é o comando.

--- marcar "usar secret" troca de modo e limpa o valor digitado
function test_add_env__usar_secret_marca_e_limpa_o_valor()
    local vm =
        viewmodel_test("views/components/add_env_form/add_env_form.vm.luau", {
            scope = "project",
            owner = "p1",
        })
    vm:set("env_value", "abc")
    vm:call("use_secret", "true")
    assert_eq(vm:get("from_secret"), true)
    assert_eq(vm:get("env_value"), "")
    vm:call("use_secret", "false")
    assert_eq(vm:get("from_secret"), false)
end
