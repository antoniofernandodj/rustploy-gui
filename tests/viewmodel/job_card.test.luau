--!nonstrict
-- Os botões do cartão de job e da tela do job (job_card.vm.luau, job.vm.luau):
-- cada comando manda o RPC certo.

local component = require("stores_de_tela").wrap(component)
local function nova()
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:eval([[
        local State = require("infra/state")
        State.enviados = {}
        State.jobs_inflight = {}
        State.jobs_by_id = {
            job_1 = {
                id = "job_1",
                name = "bucket",
                enabled = true,
                project_id = "prj_1",
                compose = "services: {}",
                main_service = "job",
                env_vars = {},
                env_comments = {},
            },
        }
        State.api = {
            -- o `fetch` de verdade: ele chama o `rpc_checked` deste falso
            fetch = require("infra/net/api").fetch,
            rpc_checked = function(_, command)
                table.insert(State.enviados, (next(command)))
                return true, { JobWarmRequested = { already_warm = false } }
            end,
            rpc = function()
                return false, "sem snapshot no teste"
            end,
        }
    ]])
    tela:set("screen", "shell")
    return tela
end

local function enviados(tela)
    return tela:eval([[
        return table.concat(require("infra/state").enviados, ",")
    ]])
end

local function cartao()
    local tela = nova()
    tela:set("view", "project_services")
    tela:set("project_tab", "jobs")
    tela:set(
        "project_jobs_grid",
        json.array({
            { cards = json.array({ { id = "job_1", name = "bucket" } }) },
        })
    )
    tela:render()
    return tela, tela:vm("JobCard", 1)
end

function test_rodar_agora_manda_JobRunNow()
    local tela, vm = cartao()
    vm:call("run_now", "job_1")
    assert_eq(enviados(tela), "JobRunNow")
end

function test_pausar_reenvia_o_job_pelo_JobUpdate()
    local tela, vm = cartao()
    vm:call("toggle", "job_1")
    assert_eq(enviados(tela), "JobUpdate")
end

function test_aquecer_manda_JobWarm()
    local tela, vm = cartao()
    vm:call("warm", "job_1")
    assert_eq(enviados(tela), "JobWarm")
end

function test_apagar_cancelando_nao_manda_nada()
    local tela, vm = cartao()
    vm:call("delete", "job_1")
    tela:answer(false)
    assert_eq(enviados(tela), "")
end

function test_apagar_confirmando_manda_JobDelete()
    local tela, vm = cartao()
    vm:call("delete", "job_1")
    tela:answer(true)
    assert_eq(enviados(tela), "JobDelete")
end

function test_a_tela_do_job_tem_os_mesmos_comandos()
    local tela = nova()
    tela:set("view", "projects")
    tela:eval([[ require("handlers/jobs/job_screen").open("job_1") ]])
    tela:set("job_detail", json.array({ { id = "job_1" } }))
    tela:render()
    local vm = tela:vm("JobView")
    vm:call("run_now", "job_1")
    vm:call("warm", "job_1")
    assert_eq(enviados(tela), "JobRunNow,JobWarm")
end
