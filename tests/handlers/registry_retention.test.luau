--!nonstrict
-- Retenção de tags do registry
-- (views/home/runtime/retention_form/retention_form.component.gv).

local function form(props)
    return viewmodel_test(
        "views/home/runtime/retention_form/retention_form.vm.luau",
        props
    )
end

function test_o_formulario_parte_do_salvo()
    local vm = form({ saved_enabled = true, saved_keep_last = "7" })
    assert_eq(vm:get("enabled"), true)
    assert_eq(vm:get("keep_last"), "7")
end

--- sem conexão, salvar não faz nada (a conexão pode cair no instante do
--- clique)
function test_salvar_sem_conexao_e_inerte()
    local vm = form({ saved_enabled = false, saved_keep_last = "" })
    assert_eq(vm:get("keep_last"), "10")
    vm:call("save")
    assert_eq(#vm:toasts(), 0)
end
