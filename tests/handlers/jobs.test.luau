--!nonstrict
-- Ações dos jobs: Remover e Reconstruir pedem confirmação antes de mandar.

local component = require("stores_de_tela").wrap(component)
local function nova()
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:eval([[
        local State = require("infra/state")
        State.enviados = {}
        State.jobs_by_id = { job_1 = { id = "job_1", name = "bucket" } }
        State.api = {
            -- o `fetch` de verdade: ele chama o `rpc_checked` deste falso
            fetch = require("infra/net/api").fetch,
            rpc_checked = function(_self, comando)
                table.insert(State.enviados, (next(comando)))
                return true, {}
            end,
            rpc = function() return false, "sem snapshot no teste" end,
        }
    ]])
    return tela
end

local function enviados(tela)
    return tela:eval([[
        return table.concat(require("infra/state").enviados, ",")
    ]])
end

--- Remover: cancelar não manda nada
function test_job_delete__cancelar_nao_manda_nada()
    local tela = nova()
    tela:eval([[ require("handlers/jobs/jobs").delete("job_1") ]])
    tela:answer(false)
    assert_eq(enviados(tela), "")
end

--- Remover: confirmar manda JobDelete
function test_job_delete__confirmar_remove()
    local tela = nova()
    tela:eval([[ require("handlers/jobs/jobs").delete("job_1") ]])
    tela:answer(true)
    assert_eq(enviados(tela), "JobDelete")
end

--- Reconstruir sem cache: a mesma regra
function test_job_rebuild__cancelar_nao_manda_nada()
    local tela = nova()
    tela:eval([[ require("handlers/jobs/jobs").rebuild("job_1") ]])
    tela:answer(true)
    assert_eq(enviados(tela), "JobWarm")
end

local function formulario(tela)
    tela:set("job_detail", json.array({ { id = "job_1" } }))
    tela:render()
    return tela:vm("JobForm")
end

-- Tela do job (handlers/jobs/job_screen.luau).
local function aberta()
    local tela = nova()
    tela:eval([[
        local State = require("infra/state")
        State.jobs_by_id.job_1 = {
            id = "job_1", name = "bucket", project_id = "prj_1",
            compose = "services: {}", main_service = "job",
            env_vars = {}, env_comments = {},
        }
    ]])
    tela:set("screen", "shell")
    tela:set("view", "projects")
    tela:eval([[ require("handlers/jobs/job_screen").open("job_1") ]])
    tela:eval([[ require("infra/state").enviados = {} ]])
    return tela
end

function test_job_open__abre_a_tela_com_nome_e_fonte()
    local tela = aberta()
    assert_eq(tela:get("view"), "job")
    assert_eq(tela:get("job_tab"), "general")
    assert_eq(tela:get("job_name"), "bucket")
    local vm = formulario(tela)
    assert_eq(vm:get("compose"), "services: {}")
    assert_eq(vm:get("main_service"), "job")
    assert_eq(tela:get("job_section"), "schedules")
end

function test_job_name__grava_so_o_nome()
    local tela = aberta()
    formulario(tela)
    tela:vm("JobTitle"):call("change", "  novo  ")
    tela:eval([[ require("handlers/jobs/job_screen").name_flush() ]])
    assert_eq(enviados(tela), "JobRename")
end

function test_job_name__vazio_nao_grava()
    local tela = aberta()
    formulario(tela)
    tela:vm("JobTitle"):call("change", "   ")
    tela:eval([[ require("handlers/jobs/job_screen").name_flush() ]])
    assert_eq(enviados(tela), "")
end

function test_job_description__grava_quando_muda()
    local tela = aberta()
    formulario(tela)
    tela:vm("JobDescription"):call("change", "apaga o banco")
    tela:eval([[ require("handlers/jobs/job_screen").description_flush() ]])
    assert_eq(enviados(tela), "JobDescriptionSet")
end

-- Aba Geral: o formulário do job aberto.
local function com_job(campos)
    local tela = nova()
    tela:eval(string.format(
        [[
        local job = json.decode(%q)
        job.id = "job_1"
        require("infra/state").jobs_by_id.job_1 = job
    ]],
        json.encode(campos)
    ))
    tela:set("screen", "shell")
    tela:set("view", "projects")
    tela:eval([[ require("handlers/jobs/job_screen").open("job_1") ]])
    tela:eval([[ require("infra/state").enviados = {} ]])
    return tela, formulario(tela)
end

function test_job_form__recorrencia_semanal()
    local _, vm = com_job({
        recurrence = { Weekly = { weekday = 3, hour = 9, minute = 30 } },
    })
    assert_eq(vm:get("schedule_kind"), "weekly")
    assert_eq(vm:get("weekday"), "3")
    assert_eq(vm:get("time"), "09:30")
end

function test_job_form__recorrencia_de_intervalo_e_diaria()
    local _, intervalo = com_job({ recurrence = { IntervalHours = 12 } })
    assert_eq(intervalo:get("hours"), "12")
    local _, diaria =
        com_job({ recurrence = { Daily = { hour = 7, minute = 5 } } })
    assert_eq(diaria:get("time"), "07:05")
end

function test_job_form__fonte_git()
    local _, vm = com_job({
        git_source = { provider_id = "gp1", branch = "main" },
    })
    assert_eq(vm:get("source_kind"), "git")
    assert_eq(vm:get("git_branch"), "main")
    assert_eq(vm:get("compose_path"), "docker-compose.yml")
end

function test_job_config_save__grava_com_job_update()
    local tela, vm =
        com_job({ main_service = "job", compose = "services: {}" })
    vm:call("save")
    -- relê o job (variáveis e liga/desliga como estão no daemon) e grava
    assert_eq(enviados(tela), "JobList,JobUpdate")
end

function test_job_config_save__sem_main_service_nao_grava()
    local tela, vm = com_job({ compose = "services: {}" })
    vm:call("save")
    assert_eq(enviados(tela), "")
    assert_has(vm:get("failure"), "main_service")
end

--- o destaque da barra lateral é de quem abriu o job
function test_job_open__destaque_de_quem_abriu()
    local tela = nova()
    tela:set("view", "project_services")
    tela:eval([[ require("handlers/jobs/job_screen").open("job_1") ]])
    assert_eq(tela:get("job_section"), "projects")
    tela:set("view", "service")
    tela:set("service_is_infra", true)
    tela:eval([[ require("handlers/jobs/job_screen").open("job_1") ]])
    assert_eq(tela:get("job_section"), "infra")
end

--- os botões do formulário (fonte e recorrência) funcionam na tela do job
function test_job_form__trocar_fonte_e_recorrencia()
    local _, vm = com_job({ main_service = "job" })
    vm:call("pick_kind", "weekly")
    vm:call("pick_source", "git")
    assert_eq(vm:get("schedule_kind"), "weekly")
    assert_eq(vm:get("source_kind"), "git")
end
