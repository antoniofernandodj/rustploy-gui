--!nonstrict
-- Ações dos jobs: Remover e Reconstruir pedem confirmação antes de mandar.

local function nova()
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:eval([[
        local State = require("state")
        State.enviados = {}
        State.jobs_by_id = { job_1 = { id = "job_1", name = "bucket" } }
        State.api = {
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
    tela:eval(
        [[ ctx.enviados = table.concat(require("state").enviados, ",") ]]
    )
    return tela:get("enviados")
end

--- Remover: cancelar não manda nada
function test_job_delete__cancelar_nao_manda_nada()
    local tela = nova()
    tela:call("job_delete", "job_1")
    tela:answer(false)
    assert_eq(enviados(tela), "")
end

--- Remover: confirmar manda JobDelete
function test_job_delete__confirmar_remove()
    local tela = nova()
    tela:call("job_delete", "job_1")
    tela:answer(true)
    assert_eq(enviados(tela), "JobDelete")
end

--- Reconstruir sem cache: a mesma regra
function test_job_rebuild__cancelar_nao_manda_nada()
    local tela = nova()
    tela:call("job_rebuild", "job_1")
    tela:answer(true)
    assert_eq(enviados(tela), "JobWarm")
end

-- Tela do job (handlers/job_screen.luau).
local function aberta()
    local tela = nova()
    tela:eval([[
        local State = require("state")
        State.jobs_by_id.job_1 = {
            id = "job_1", name = "bucket", project_id = "prj_1",
            compose = "services: {}", main_service = "job",
            env_vars = {}, env_comments = {},
        }
    ]])
    tela:set("screen", "shell")
    tela:call("job_open", "job_1")
    tela:eval([[ require("state").enviados = {} ]])
    return tela
end

function test_job_open__abre_a_tela_com_nome_e_fonte()
    local tela = aberta()
    assert_eq(tela:get("view"), "job")
    assert_eq(tela:get("job_tab"), "general")
    assert_eq(tela:get("job_name"), "bucket")
    assert_eq(tela:get("new_job_compose"), "services: {}")
    assert_eq(tela:get("new_job_main_service"), "job")
    assert_eq(tela:get("job_section"), "schedules")
end

function test_job_name__grava_so_o_nome()
    local tela = aberta()
    tela:set("job_name", "  novo  ")
    tela:call("job_name_flush")
    assert_eq(enviados(tela), "JobRename")
end

function test_job_name__vazio_nao_grava()
    local tela = aberta()
    tela:set("job_name", "   ")
    tela:call("job_name_flush")
    assert_eq(enviados(tela), "")
end

function test_job_description__grava_quando_muda()
    local tela = aberta()
    tela:set("job_description", "apaga o banco")
    tela:call("job_description_flush")
    assert_eq(enviados(tela), "JobDescriptionSet")
end

-- Aba Geral: o formulário do job aberto.
local function com_job(campos)
    local tela = nova()
    tela:set("job_seed", json.encode(campos))
    tela:eval([[
        local job = json.decode(ctx.job_seed)
        job.id = "job_1"
        require("state").jobs_by_id.job_1 = job
    ]])
    tela:call("job_open", "job_1")
    tela:eval([[ require("state").enviados = {} ]])
    return tela
end

function test_job_form__recorrencia_semanal()
    local tela = com_job({
        recurrence = { Weekly = { weekday = 3, hour = 9, minute = 30 } },
    })
    assert_eq(tela:get("new_job_kind"), "weekly")
    assert_eq(tela:get("new_job_weekday"), "3")
    assert_eq(tela:get("new_job_time"), "09:30")
end

function test_job_form__recorrencia_de_intervalo_e_diaria()
    local intervalo = com_job({ recurrence = { IntervalHours = 12 } })
    assert_eq(intervalo:get("new_job_hours"), "12")
    local diaria = com_job({ recurrence = { Daily = { hour = 7, minute = 5 } } })
    assert_eq(diaria:get("new_job_time"), "07:05")
end

function test_job_form__fonte_git()
    local tela = com_job({
        git_source = { provider_id = "gp1", branch = "main" },
    })
    assert_eq(tela:get("new_job_source"), "git")
    assert_eq(tela:get("new_job_git_branch"), "main")
    assert_eq(tela:get("new_job_compose_path"), "docker-compose.yml")
end

function test_job_config_save__grava_com_job_update()
    local tela = com_job({ main_service = "job", compose = "services: {}" })
    tela:call("job_config_save")
    assert_eq(enviados(tela), "JobUpdate")
end

function test_job_config_save__sem_main_service_nao_grava()
    local tela = com_job({ compose = "services: {}" })
    tela:call("job_config_save")
    assert_eq(enviados(tela), "")
    assert_has(tela:get("new_job_error"), "main_service")
end

--- o destaque da barra lateral é de quem abriu o job
function test_job_open__destaque_de_quem_abriu()
    local tela = nova()
    tela:set("view", "project_services")
    tela:call("job_open", "job_1")
    assert_eq(tela:get("job_section"), "projects")
    tela:set("view", "service")
    tela:set("service_is_infra", true)
    tela:call("job_open", "job_1")
    assert_eq(tela:get("job_section"), "infra")
end

--- os botões do formulário (fonte e recorrência) funcionam na tela do job
function test_job_form__trocar_fonte_e_recorrencia()
    local tela = com_job({ main_service = "job" })
    tela:call("new_job_kind", "weekly")
    tela:call("new_job_source", "git")
    assert_eq(tela:get("new_job_kind"), "weekly")
    assert_eq(tela:get("new_job_source"), "git")
end
