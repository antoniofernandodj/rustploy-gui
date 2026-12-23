--!strict
-- handlers/shell/explorer_group.luau — as ações sobre vários itens do
-- Explorador. O que cabe a cada grupo vem de presentation/explorer_selection;
-- aqui se confirma, se executa um item por vez e se resume o resultado num só
-- aviso.

local State = require("../../infra/state")
local Protocol = require("../../types/protocol")
local Tree = require("../../presentation/explorer_tree")
local Selection = require("../../presentation/explorer_selection")
local JobsApi = require("../../domain/jobs_api")
local ExplorerApi = require("explorer_api")
local Edit = require("explorer_edit")
local Stream = require("stream")
local DesktopLayout = require("desktop_layout")
local Bundle = require("../services/bundle")
local Volumes = require("../services/volumes")
local DeployPlan = require("../services/deploy_plan")
local Infra = require("../../presentation/infra_view")

local M = {}

type Nodes = { Tree.Node }
-- Faz a ação num item e devolve o erro (nil = deu certo).
type Attempt = (node: Tree.Node) -> string?

--- Uma entrada do menu do grupo, como a tela a desenha.
export type Entry = { id: string, label: string, separated: boolean }

local explorer = ExplorerApi.get

--- Os itens como as regras da seleção os leem.
function M.items(nodes: Nodes): { Selection.Item }
    local out: { Selection.Item } = {}
    for _, node in ipairs(nodes) do
        local job = State.jobs_by_id[node.ref]
        table.insert(out, {
            kind = node.kind :: string,
            enabled = node.kind ~= "job" or (job ~= nil and job.enabled),
        })
    end
    return out
end

local LABELS: { [string]: () -> string } = {
    deploy = function()
        return i18n.t("explorer.menu_deploy")
    end,
    reload = function()
        return i18n.t("explorer.menu_reload")
    end,
    stop = function()
        return i18n.t("explorer.menu_stop")
    end,
    run_now = function()
        return i18n.t("explorer.menu_run_now")
    end,
    pause_job = function()
        return i18n.t("explorer.menu_pause_job")
    end,
    enable_job = function()
        return i18n.t("explorer.menu_enable_job")
    end,
    cut = function()
        return i18n.t("explorer.cut")
    end,
    copy = function()
        return i18n.t("explorer.copy")
    end,
    export = function()
        return i18n.t("explorer.menu_export")
    end,
    pin_desktop = function()
        return i18n.t("explorer.menu_pin")
    end,
    delete_service = function()
        return i18n.t("explorer.menu_delete_services")
    end,
    delete_job = function()
        return i18n.t("explorer.menu_delete_jobs")
    end,
}

--- "Parar (3)".
function M.label(action: string, count: number): string
    local text = LABELS[action]
    return (if text then text() else action) .. " (" .. tostring(count) .. ")"
end

--- As entradas do menu para os itens escolhidos.
function M.entries(nodes: Nodes): { Entry }
    local out: { Entry } = {}
    for _, action in ipairs(Selection.actions(M.items(nodes))) do
        table.insert(out, {
            id = action.id,
            label = M.label(action.id, action.count),
            separated = action.separated,
        })
    end
    return out
end

--- O que a barra de status diz do grupo: `3 itens escolhidos · serviços`.
function M.summary(nodes: Nodes): string
    local group = Selection.group(M.items(nodes))
    local what = if group == "services" or group == "infra"
        then i18n.tr("serviços")
        elseif group == "jobs" then i18n.tr("jobs")
        elseif group == "folders" then i18n.tr("projetos e ambientes")
        elseif group == "links" then i18n.tr("atalhos da Infra")
        else i18n.tr("seleção mista")
    return string.format(i18n.tr("%d itens escolhidos"), #nodes)
        .. " · "
        .. what
end

-- ── Executar e resumir ───────────────────────────────────────────────────

local function names_of(nodes: Nodes): string
    local names = {}
    for _, node in ipairs(nodes) do
        table.insert(names, node.name)
    end
    return table.concat(names, ", ")
end

-- `3 parados · 1 falhou: worker (o container não respondeu)`.
local function report(done: string, count: number, failures: { string }): ()
    local parts = {}
    if count > 0 then
        table.insert(parts, string.format(done, count))
    end
    if #failures > 0 then
        table.insert(
            parts,
            string.format(i18n.tr("%d falhou"), #failures)
                .. ": "
                .. table.concat(failures, "; ")
        )
    end
    if #parts == 0 then
        return
    end
    toast {
        message = table.concat(parts, " · "),
        kind = if #failures > 0
            then (if count > 0 then "warning" else "error")
            else "success",
    }
end

local function refresh(): ()
    Stream.refresh_now()
    explorer().publish()
    broadcast("server_changed")
end

-- Um por vez, e o resumo no fim.
local function each(nodes: Nodes, done: string, attempt: Attempt): ()
    local count = 0
    local failures: { string } = {}
    for _, node in ipairs(nodes) do
        local problem = attempt(node)
        if problem then
            table.insert(failures, node.name .. " (" .. problem .. ")")
        else
            count += 1
        end
    end
    report(done, count, failures)
    refresh()
end

local function ask(title: string, message: string, label: string): boolean
    return confirm {
        title = title,
        message = message,
        confirm_label = label,
        destructive = true,
    }
end

local function send(command: Protocol.Command): string?
    local api = State.api
    if not api then
        return i18n.tr("sem conexão")
    end
    local ok, response = api:rpc_checked(command)
    return if ok then nil else tostring(response)
end

-- ── Serviços ─────────────────────────────────────────────────────────────

local function reload(nodes: Nodes): ()
    each(nodes, i18n.tr("%d reiniciando"), function(node)
        return send { ServiceReload = { service_id = node.ref } }
    end)
end

local function stop(nodes: Nodes): ()
    local confirmed = ask(
        string.format(i18n.tr("Parar %d serviços?"), #nodes),
        i18n.tr(
            "O tráfego para eles será interrompido até um novo deploy: "
        )
            .. names_of(nodes)
            .. ".",
        i18n.tr("Parar")
    )
    if not confirmed then
        return
    end
    each(nodes, i18n.tr("%d parado(s)"), function(node)
        return send { ServiceStop = { service_id = node.ref } }
    end)
end

-- Os jobs disparados por estes serviços: o daemon os remove junto.
local function triggered_jobs(nodes: Nodes): { string }
    local chosen: { [string]: boolean } = {}
    for _, node in ipairs(nodes) do
        chosen[node.ref] = true
    end
    local names = {}
    for _, job in State.jobs_by_id do
        if job.trigger_service_id and chosen[job.trigger_service_id] then
            table.insert(names, tostring(job.name))
        end
    end
    table.sort(names)
    return names
end

local function delete_services(nodes: Nodes): ()
    local message = i18n.tr("Estes serviços serão parados e removidos: ")
        .. names_of(nodes)
        .. "."
    local jobs = triggered_jobs(nodes)
    if #jobs > 0 then
        message ..= " " .. i18n.tr(
            "Os jobs que dependem deles também serão removidos: "
        ) .. table.concat(jobs, ", ") .. "."
    end
    local confirmed = ask(
        string.format(i18n.tr("Parar e remover %d serviços?"), #nodes),
        message .. i18n.tr(" Essa ação não pode ser desfeita."),
        i18n.tr("Remover")
    )
    if not confirmed then
        return
    end
    local delete_volumes = confirm {
        title = i18n.tr(
            "Apagar também os volumes destes serviços (os dados)?"
        ),
        message = i18n.tr(
            "Apagar = os dados são apagados, sem volta. Manter = os volumes "
                .. "ficam no servidor e aparecem como órfãos na tela Runtime "
                .. "→ "
                .. "Volumes."
        ),
        confirm_label = i18n.tr("Apagar os dados"),
        cancel_label = i18n.tr("Manter os volumes"),
        destructive = true,
    }
    -- Um volume emprestado só sai pela exclusão de um serviço sozinho, que o
    -- mostra pelo nome.
    local kept: { string } = {}
    for _, node in ipairs(nodes) do
        for _, volume in ipairs(Volumes.borrowed_by(node.ref)) do
            table.insert(kept, volume)
        end
    end
    each(nodes, i18n.tr("%d removido(s)"), function(node)
        return send { ServiceStop = { service_id = node.ref } }
            or send {
                ServiceDelete = {
                    id = node.ref,
                    delete_volumes = delete_volumes == true,
                    delete_external_volumes = false,
                },
            }
    end)
    if #kept > 0 then
        toast {
            message = i18n.tr("Volumes emprestados mantidos: ")
                .. table.concat(kept, ", "),
            kind = "info",
        }
    end
    Infra.load()
end

local function export(nodes: Nodes): ()
    for _, node in ipairs(nodes) do
        Bundle.open_export_window(node.ref)
    end
end

-- ── Deploy de vários ─────────────────────────────────────────────────────

-- Um serviço do plano somado: a onda em que entra, e se foi escolhido ou veio
-- como dependência.
type Step = {
    service_id: string,
    name: string,
    wave: number,
    status: string,
    chosen: boolean,
}

--- Soma os planos num só: sem repetir serviço, as dependências antes de quem
--- precisa delas. Uma dependência que já está no ar fica de fora.
function M.merge_plans(
    plans: { { Protocol.DeployBatchItem } },
    chosen: { [string]: boolean }
): { Step }
    local by_id: { [string]: Step } = {}
    for _, plan in ipairs(plans) do
        for _, item in ipairs(plan) do
            local known = by_id[item.service_id]
            if known then
                known.wave = math.max(known.wave, item.wave)
                if item.status == "Queued" then
                    known.status = "Queued"
                end
            else
                by_id[item.service_id] = {
                    service_id = item.service_id,
                    name = item.service_name,
                    wave = item.wave,
                    status = item.status :: string,
                    chosen = chosen[item.service_id] == true,
                }
            end
        end
    end
    local steps: { Step } = {}
    for _, step in pairs(by_id) do
        if step.chosen or step.status ~= "Skipped" then
            table.insert(steps, step)
        end
    end
    table.sort(steps, function(left, right)
        if left.wave == right.wave then
            return string.lower(left.name) < string.lower(right.name)
        end
        return left.wave < right.wave
    end)
    return steps
end

local function plan_steps(steps: { Step }): { DeployPlan.Step }
    local list: { DeployPlan.Step } = {}
    for _, step in ipairs(steps) do
        table.insert(list, {
            service_id = step.service_id,
            service_name = step.name,
            status = step.status,
            note = if step.chosen
                then i18n.tr("escolhido")
                else i18n.tr("dependência"),
        })
    end
    return list
end

local function deploy(nodes: Nodes): ()
    local api = State.api
    if not api then
        return
    end
    local chosen: { [string]: boolean } = {}
    local plans: { { Protocol.DeployBatchItem } } = {}
    local failures: { string } = {}
    for _, node in ipairs(nodes) do
        local ok, response = api:rpc_checked {
            DeployWithDependenciesPlan = {
                service_id = node.ref,
                skip_running = true,
            },
        }
        if ok and response.DeployBatch then
            chosen[node.ref] = true
            table.insert(plans, response.DeployBatch)
        else
            local problem = if ok
                then i18n.tr("resposta inesperada do daemon")
                else tostring(response)
            table.insert(failures, node.name .. " (" .. problem .. ")")
        end
    end
    local steps = M.merge_plans(plans, chosen)
    if #steps == 0 then
        report("", 0, failures)
        return
    end
    local problems = if #failures > 0
        then i18n.tr("Ficam de fora: ") .. table.concat(failures, "; ")
        else ""
    local choice, skipped = DeployPlan.ask("deploy_group", plan_steps(steps), {
        title = i18n.t("deploy_plan.group_title"),
        message = problems,
    })
    if choice ~= "accept" then
        return
    end
    for _, step in ipairs(steps) do
        if
            step.chosen
            and not DeployPlan.can_skip({
                DeployWithDependenciesPlan = {
                    service_id = step.service_id,
                    skip_running = true,
                    skip = skipped,
                },
            }, skipped)
        then
            return
        end
    end
    -- Na ordem do plano, um pedido por escolhido. O daemon não repete o que já
    -- está na fila nem a dependência que já está no ar.
    local queued = 0
    for _, step in ipairs(steps) do
        if step.chosen and not table.find(skipped, step.service_id) then
            local ok, response = api:rpc_checked {
                DeployWithDependencies = {
                    service_id = step.service_id,
                    skip_running = true,
                    skip = skipped,
                },
            }
            if ok and response.DeployBatch then
                for _, item in ipairs(response.DeployBatch) do
                    if item.status == "Queued" then
                        queued += 1
                    end
                end
            else
                table.insert(
                    failures,
                    step.name .. " (" .. tostring(response) .. ")"
                )
            end
        end
    end
    report(i18n.tr("%d na fila de deploy"), queued, failures)
    refresh()
end

-- ── Jobs ─────────────────────────────────────────────────────────────────

local function with_job(attempt: (
    api: typeof(State.api),
    job: Protocol.Job
) -> string?): Attempt
    return function(node)
        local job = State.jobs_by_id[node.ref]
        if not State.api or not job then
            return i18n.tr("Este item não existe mais neste servidor.")
        end
        return attempt(State.api, job)
    end
end

local function run_jobs(nodes: Nodes): ()
    each(
        nodes,
        i18n.tr("%d disparado(s)"),
        with_job(function(api, job)
            if not api or State.jobs_inflight[job.id] then
                return i18n.tr("já está rodando")
            end
            local _, problem = JobsApi.run_now(api, job.id)
            return problem
        end)
    )
end

-- Só os que mudam: pausar um pausado não conta como feito.
local function set_enabled(nodes: Nodes, enabled: boolean): ()
    local changing: Nodes = {}
    for _, node in ipairs(nodes) do
        local job = State.jobs_by_id[node.ref]
        if job and job.enabled ~= enabled then
            table.insert(changing, node)
        end
    end
    each(
        changing,
        if enabled then i18n.tr("%d ativado(s)") else i18n.tr("%d pausado(s)"),
        with_job(function(api, job)
            if not api then
                return i18n.tr("sem conexão")
            end
            local _, problem = JobsApi.set_enabled(api, job, enabled)
            return problem
        end)
    )
end

local function delete_jobs(nodes: Nodes): ()
    local confirmed = ask(
        string.format(i18n.tr("Excluir %d jobs?"), #nodes),
        i18n.tr("Serão removidos, com o histórico de execuções: ")
            .. names_of(nodes)
            .. "."
            .. i18n.tr(" Essa ação não pode ser desfeita."),
        i18n.tr("Excluir")
    )
    if not confirmed then
        return
    end
    each(
        nodes,
        i18n.tr("%d removido(s)"),
        with_job(function(api, job)
            if not api then
                return i18n.tr("sem conexão")
            end
            local _, problem = JobsApi.delete(api, job.id)
            return problem
        end)
    )
end

-- ── Para qualquer item ───────────────────────────────────────────────────

local function pin(nodes: Nodes): ()
    local pins: { DesktopLayout.Pin } = {}
    for _, node in ipairs(nodes) do
        table.insert(pins, { kind = node.kind :: string, ref = node.ref })
    end
    DesktopLayout.pin_all(pins)
    toast {
        message = string.format(
            i18n.tr("%d atalho(s) na área de trabalho."),
            #pins
        ),
        kind = "success",
    }
end

local RUNNERS: { [string]: (nodes: Nodes) -> () } = {
    deploy = deploy,
    reload = reload,
    stop = stop,
    export = export,
    delete_service = delete_services,
    run_now = run_jobs,
    pause_job = function(nodes)
        set_enabled(nodes, false)
    end,
    enable_job = function(nodes)
        set_enabled(nodes, true)
    end,
    delete_job = delete_jobs,
    copy = function(_nodes)
        Edit.copy()
    end,
    cut = function(_nodes)
        Edit.cut()
    end,
    pin_desktop = pin,
}

--- Roda a ação em todos os escolhidos, ou diz por que ela não vale para eles.
function M.run(action: string, nodes: Nodes): ()
    local reason = Selection.blocked_reason(action, M.items(nodes))
    local runner = RUNNERS[action]
    if reason == nil and runner then
        runner(nodes)
        return
    end
    toast {
        message = if reason == "mixed"
            then i18n.tr(
                "Esta ação não vale para todos os itens escolhidos."
            )
            else i18n.tr("Escolha um item só para esta ação."),
        kind = "info",
    }
end

-- Para os testes: toda ação de grupo tem quem a execute e um nome.
function M.is_complete(action: string): boolean
    return RUNNERS[action] ~= nil and LABELS[action] ~= nil
end

return M
