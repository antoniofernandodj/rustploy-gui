--!nonstrict
-- Os botões do painel de envs do job (job_env_panel.vm.luau): cada comando
-- chega ao job_env_core.

local component = require("stores_de_tela").wrap(component)
local function aberta()
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:eval([[
        local State = require("infra/state")
        State.enviados = {}
        State.jobs_by_id.job_1 = {
            id = "job_1",
            name = "bucket",
            project_id = "prj_1",
            compose = "services: {}",
            main_service = "job",
            env_vars = {},
            env_comments = {},
        }
        State.api = {
            rpc_checked = function(_, command)
                table.insert(State.enviados, (next(command)))
                return true, {}
            end,
            rpc = function()
                return false, "sem snapshot no teste"
            end,
        }
    ]])
    tela:set("screen", "shell")
    tela:set("view", "projects")
    tela:eval([[ require("handlers/jobs/job_screen").open("job_1") ]])
    tela:set("job_tab", "env")
    tela:set("job_detail", json.array({ { id = "job_1" } }))
    tela:render()
    return tela, tela:vm("JobEnvPanel")
end

function test_o_botao_exportar_abre_e_fecha_o_editor_de_texto()
    local tela, vm = aberta()
    assert_eq(tela:get("job_env_text_open"), "false")
    vm:call("toggle_text")
    assert_eq(tela:get("job_env_text_open"), "true")
    vm:call("toggle_text")
    assert_eq(tela:get("job_env_text_open"), "false")
end

function test_apagar_secret_cancelando_nao_manda_nada()
    local tela, vm = aberta()
    vm:call("delete_secret", "TOKEN")
    tela:answer(false)
    assert_eq(
        tela:eval([[
        return table.concat(require("infra/state").enviados, ",")
    ]]),
        ""
    )
end
