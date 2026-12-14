--!nonstrict
-- O Model de jobs (views/scripts/domain/jobs_api.luau): o comando certo na
-- API, sem store.

local Api = require("domain/jobs_api")
local Client = require("infra/net/api")

local function fake(responses)
    local sent = {}
    return {
        sent = sent,
        -- o `fetch` de verdade: ele chama o `rpc_checked` deste falso
        fetch = Client.fetch,
        rpc_checked = function(_, command)
            table.insert(sent, command)
            return true, responses or {}
        end,
        rpc = function(_, command)
            table.insert(sent, command)
            return true, responses or {}
        end,
    }
end

function test_run_now_e_cancel_mandam_o_id()
    local api = fake()
    Api.run_now(api, "job_1")
    Api.cancel_run(api, "run_1")
    assert_eq(api.sent[1].JobRunNow.id, "job_1")
    assert_eq(api.sent[2].JobRunCancel.job_run_id, "run_1")
end

function test_set_enabled_reenvia_o_job_com_enabled_trocado()
    local api = fake()
    Api.set_enabled(
        api,
        { id = "j", name = "n", compose = "c", enabled = true },
        false
    )
    local update = api.sent[1].JobUpdate
    assert_eq(update.id, "j")
    assert_eq(update.compose, "c")
    assert_eq(update.enabled, false)
end

function test_warm_devolve_se_ja_estava_quente_e_force_so_quando_pedido()
    local api = fake({ JobWarmRequested = { already_warm = true } })
    local already, problem = Api.warm(api, "j")
    assert_eq(already, true)
    assert_nil(problem)
    assert_eq(api.sent[1].JobWarm.force, nil)
    Api.warm(api, "j", true)
    assert_eq(api.sent[2].JobWarm.force, true)
end

function test_run_logs_sem_resposta_e_lista_vazia()
    local api = fake({})
    assert_eq(#Api.run_logs(api, "run_1"), 0)
    local with = fake({ JobLogs = { "a", "b" } })
    assert_eq(#Api.run_logs(with, "run_1"), 2)
end
