--!strict
-- handlers/jobs/jobs.luau — ações do mini-app Jobs e da aba
-- "Jobs" do projeto: rodar agora, aquecer, pausar/ativar, remover, abrir a
-- janela "Novo job".

local Stores = require("../../infra/screen_stores")
local Service = Stores.service
local State = require("../../infra/state")
local Stream = require("../shell/stream")
local Util = require("../../presentation/util")
local JobsApi = require("../../domain/jobs_api")

local M = {}

-- Bloqueia o botão IMEDIATAMENTE ao clicar (antes de qualquer resposta do
-- backend chegar) e trava double-click: `State.jobs_inflight[id] = true` +
-- os dois recomputos locais (sem RPC) fazem `j.running` virar `true` na
-- HORA no mini-app Jobs e na aba Jobs do serviço — sem
-- isso o botão só desabilitava quando `refresh_now()` (rede) terminava,
-- alguns segundos depois do click. Só desbloqueia em erro (na hora, sem
-- esperar `refresh_now()`) ou depois que `refresh_now()` confirma o
-- `job_run` criado (dali em diante `j.running` já vem do snapshot real).
function M.run_now(job_id: string): ()
    local api = State.api
    if not api then
        return
    end
    if State.jobs_inflight[job_id] then
        return
    end
    State.jobs_inflight[job_id] = true
    Stream.update_open_project()
    Stream.refresh_jobs_summary_local()

    local job_run_now_ok, job_run_now_response = JobsApi.run_now(api, job_id)
    if not job_run_now_ok then
        toast { message = tostring(job_run_now_response), kind = "error" }
        State.jobs_inflight[job_id] = nil
        Stream.update_open_project()
        Stream.refresh_jobs_summary_local()
        return
    end
    toast { message = tostring(i18n.tr("Job disparado")), kind = "success" }
    Stream.refresh_now()
    State.jobs_inflight[job_id] = nil
end

-- Cancela um job_run em execução (ver
-- docs/arquivo/plano-cancelamento-de-jobs.md): mata o processo `docker compose
-- up` de verdade no daemon, não só a UI. `job_run_id` vem de `j.last_run_id` —
-- enquanto `j.running` só reflete o estado otimista (ver `job_run_now`, antes
-- do primeiro refresh confirmar o job_run novo), pode ainda apontar pro run
-- ANTERIOR; o daemon devolve NotFound nesse caso (inofensivo, só o toast de
-- erro).
function M.run_cancel(job_run_id: string): ()
    if
        not confirm {
            title = i18n.tr("Cancelar a execução?"),
            message = i18n.tr(
                "A execução em andamento será interrompida. O que ela já fez "
                    .. "não é desfeito."
            ),
            confirm_label = i18n.tr("Cancelar execução"),
            destructive = true,
        }
    then
        return
    end
    local api = State.api
    if not api or not job_run_id or job_run_id == "" then
        return
    end
    local job_run_cancel_ok, job_run_cancel_response =
        JobsApi.cancel_run(api, job_run_id)
    if job_run_cancel_ok then
        toast {
            message = tostring(i18n.tr("Cancelamento solicitado")),
            kind = "success",
        }
    else
        toast { message = tostring(job_run_cancel_response), kind = "error" }
    end
    Stream.refresh_now()
end

-- Pausa/ativa um job: `JobUpdate` substitui o registro inteiro, então
-- reenviamos os campos como estão (só invertendo `enabled`) — o Job cru vem
-- de `State.jobs_by_id`, preenchido pelo `stream.luau` a cada snapshot.
function M.toggle(job_id: string): ()
    local api = State.api
    if not api then
        return
    end
    local job = State.jobs_by_id[job_id]
    if not job then
        toast {
            message = tostring(
                i18n.tr(
                    "job não encontrado (tela desatualizada — tenta de novo)"
                )
            ),
            kind = "error",
        }
        return
    end
    local job_update_ok, job_update_response =
        JobsApi.set_enabled(api, job, not job.enabled)
    if job_update_ok then
        toast {
            message = tostring(
                job.enabled and i18n.tr("Job pausado")
                    or i18n.tr("Job ativado")
            ),
            kind = "success",
        }
    else
        toast {
            message = tostring(job_update_response),
            kind = "error",
        }
    end
    Stream.refresh_now()
end

-- Abre a janela de cadastro de job (motor Glacier próprio, isolado). Passa a
-- conexão atual + os catálogos de projetos/serviços JÁ BUSCADOS pelo snapshot
-- (a janela filha não pode buscar no init — só ações despachadas rodam o
-- fetch). Ao concluir, ela emite broadcast("job_created"), recebido por
-- on_broadcast em handlers/projects/projects.luau. Ver
-- views/new_job_window.screen.gv.
local function open_new_job(preset: { [string]: any }): ()
    local snap = State.snap
    local projects = {}
    for _, project in ipairs((snap and snap.projects) or {}) do
        table.insert(projects, { id = project.id, name = project.name })
    end
    local services = {}
    for _, service in ipairs((snap and snap.services) or {}) do
        local service_record = service.service
        if service_record then
            table.insert(services, {
                id = service_record.id,
                name = service_record.spec.name,
                project_id = service_record.spec.project_id,
            })
        end
    end
    local data: { [string]: any } = {
        ["store.api.api_url"] = Stores.api.api_url or "",
        ["store.credential.api_token"] = Stores.credential.api_token or "",
        ["store.new_job_window.new_job_projects"] = json.encode(projects),
        ["store.new_job_window.new_job_services"] = json.encode(services),
    }
    for key, value in preset do
        data[key] = value
    end
    open_window {
        component = "new_job",
        size = "772 772",
        decorations = false,
        resizable = true,
        data = data,
    }
end

function M.open_new_job_window(): ()
    open_new_job({})
end

type SecretScope = { service: string?, suffix: string }

-- Os secrets que o job pode usar, em JSON. São buscados aqui porque a janela
-- filha não busca no próprio init.
local function secret_options(
    project_id: string,
    scopes: { SecretScope }
): string
    local api = State.api
    local options = {}
    local seen: { [string]: boolean } = {}
    for _, scope in ipairs(scopes) do
        local response = api
            and api:fetch {
                SecretList = {
                    project_id = project_id,
                    service_id = scope.service,
                },
            }
        for _, name in ipairs(response and response.SecretNames or {}) do
            if not seen[name] then
                seen[name] = true
                table.insert(
                    options,
                    { name = name, label = name .. scope.suffix }
                )
            end
        end
    end
    return json.encode(json.array(options))
end

-- "+ Novo job" da aba Jobs do serviço.
function M.open_new_job_for_service(): ()
    local api = State.api
    local service_id = Stores.selection_service.selected_service or ""
    local project_id = Service.service_project_id or ""
    if not api or service_id == "" then
        return
    end
    local options = secret_options(project_id, {
        { service = service_id :: string?, suffix = i18n.tr(" (serviço)") },
        { service = nil, suffix = i18n.tr(" (projeto)") },
    })
    local preset = "store.new_job_window.new_job_preset_"
    open_new_job {
        [preset .. "project_id"] = project_id,
        [preset .. "project_name"] = Service.service_project or "",
        [preset .. "service_id"] = service_id,
        [preset .. "service_name"] = Service.service_name or "",
        [preset .. "secret_options"] = options,
    }
end

--- "Novo job" da pasta de um projeto, no Explorador.
function M.open_new_job_for_project(project_id: string, name: string): ()
    local preset = "store.new_job_window.new_job_preset_"
    open_new_job {
        [preset .. "project_id"] = project_id,
        [preset .. "project_name"] = name,
        [preset .. "secret_options"] = secret_options(
            project_id,
            { { service = nil, suffix = i18n.tr(" (projeto)") } }
        ),
    }
end

-- Logs da última execução de um job — mesma janela genérica de logs
-- (log_window.gv/.luau) usada por runtime/build, agora apontando pro SSE
-- dedicado `/api/jobs/runs/<id>/logs` (ver Event::JobLogLine).
function M.open_logs_window(job_run_id: string): ()
    if not job_run_id or job_run_id == "" then
        return
    end
    local api = State.api
    local seed = if api
        then JobsApi.run_logs(api, job_run_id)
        else json.array({})
    require("../shell/mini_apps").open_log {
        title = i18n.tr("Job — ") .. string.sub(job_run_id, 1, 12),
        data = {
            ["store.api.api_url"] = Stores.api.api_url or "",
            ["store.credential.api_token"] = Stores.credential.api_token or "",
            ["store.log_window.log_window_title"] = i18n.tr("Job · ")
                .. string.sub(job_run_id, 1, 12),
            ["store.log_window.log_window_stream_url"] = "/api/jobs/runs/"
                .. job_run_id
                .. "/logs",
            ["store.log_window.log_window_seed"] = seed,
        },
    }
end

-- O daemon tira o job apagado da fila de pré-deploy dos serviços sem avisar:
-- a confirmação nomeia quem perde a verificação.
local function pre_deploy_warning(job_id: string): string
    local names = {}
    for _, item in ipairs((State.snap and State.snap.services) or {}) do
        local record = item.service
        if
            record
            and table.find(Util.pre_deploy_checks(record.spec), job_id)
        then
            table.insert(names, record.spec.name)
        end
    end
    if #names == 0 then
        return ""
    end
    return "\n\n"
        .. i18n.tr("Estes serviços perdem a verificação de pré-deploy: ")
        .. table.concat(names, ", ")
end

function M.delete(job_id: string): ()
    local api = State.api
    if not api then
        return
    end
    -- Confirma antes de apagar, como a webui ("Remover este job? Ação
    -- irreversível.") e como os demais botões destrutivos do app.
    local job = State.jobs_by_id[job_id]
    local job_name = job and job.name or job_id
    local confirmed = confirm {
        title = i18n.tr("Remover job?"),
        message = i18n.tr('O job "') .. tostring(job_name) .. i18n.tr(
            '" será removido e não poderá ser recuperado.'
        ) .. pre_deploy_warning(job_id),
        confirm_label = i18n.tr("Remover"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    local job_delete_ok, job_delete_response = JobsApi.delete(api, job_id)
    if job_delete_ok then
        toast { message = tostring(i18n.tr("Job removido")), kind = "success" }
    else
        toast { message = tostring(job_delete_response), kind = "error" }
    end
    Stream.refresh_now()
end

-- Reconstrói o job do zero (`JobWarm` com `force`): rebaixa as imagens e refaz
-- o build sem cache, mesmo com o job quente. Leva minutos e segura a vaga
-- única da fila de jobs, então pede confirmação antes. O fim chega em
-- `Event::JobWarmChanged`.
function M.rebuild(job_id: string): ()
    local api = State.api
    if not api then
        return
    end
    local job = State.jobs_by_id[job_id]
    local job_name = job and job.name or job_id
    local confirmed = confirm {
        title = i18n.tr("Reconstruir sem cache?"),
        message = i18n.tr('O job "')
            .. tostring(job_name)
            .. i18n.tr(
                '" será reconstruído do zero (sem cache e com as imagens base '
                    .. "rebaixadas). Isso pode levar vários minutos e ocupa a "
                    .. "fila de jobs enquanto roda."
            ),
        confirm_label = i18n.tr("Reconstruir"),
    }
    if not confirmed then
        return
    end
    local already_warm, problem = JobsApi.warm(api, job_id, true)
    if already_warm == nil then
        toast { message = tostring(problem), kind = "error" }
        return
    end
    toast {
        message = tostring(i18n.tr("Reconstrução iniciada")),
        kind = "success",
    }
    Stream.refresh_now()
end

-- Aquece o job (baixa as imagens que faltam e popula o cache de build) sem
-- executá-lo. Já quente: o daemon não dispara nada e só avisa. o fim do
-- aquecimento chega depois, em `Event::JobWarmChanged`
-- (handlers/shell/stream.luau).
function M.warm(job_id: string): ()
    local api = State.api
    if not api then
        return
    end
    local already_warm, problem = JobsApi.warm(api, job_id)
    if already_warm == nil then
        toast { message = tostring(problem), kind = "error" }
        return
    end
    if already_warm then
        toast {
            message = tostring(i18n.tr("Job já está aquecido")),
            kind = "success",
        }
    else
        toast {
            message = tostring(i18n.tr("Aquecimento iniciado")),
            kind = "success",
        }
    end
    Stream.refresh_now()
end

return M
