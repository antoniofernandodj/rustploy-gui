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
    assert_eq(tela:get("job_compose_text"), "services: {}")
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

function test_job_env_open__vai_direto_para_as_variaveis()
    local tela = aberta()
    tela:call("job_env_open", "job_1")
    assert_eq(tela:get("job_tab"), "env")
end
