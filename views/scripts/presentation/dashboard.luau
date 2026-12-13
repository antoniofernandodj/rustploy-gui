--!strict
-- presentation/dashboard.luau — builders de lista do dashboard
-- (deployments/projects/ services/docker/ingress/monitoring/deploy engine),
-- mesma forma JSON que view.rs produzia. Iterado pelos ForEach dos templates
-- via a fachada format.luau.

local Types = require("types")
type ServicePair = Types.ServicePair
type MetricsMap = Types.MetricsMap
type GridCard = Types.GridCard

local Time = require("time")
local Jobs = require("jobs")
local Util = require("util")
local StateGit = require("state_git")
local Screens = require("../infra/screen_stores")

local M = {}

-- Nº de colunas da grade de cards (services/projects). glacier não reestrutura
-- Row↔Column via @media, então o número de colunas tem que ser decidido aqui
-- (recalculado a cada snapshot, ~2s). O que importa é a largura que SOBRA para
-- a grade, não a da janela: a sidebar-gaveta (264) come espaço enquanto está
-- aberta (`Screens.shell.menu`, o ☰ da topbar) e o `.content` tem padding
-- lateral — contar só a janela dava 3 colunas de ~235px numa janela de 1100px,
-- e o card era esmagado (o `name:`/`id:` do container quebrava em várias
-- linhas). Cada card precisa de CARD_MIN px; cabem os que couberem, entre 1 e
-- 3.
local CARD_MIN = 350
local SIDEBAR = 264
local CARD_GAP = 16
local function grid_metrics(): (number, number, number)
    local viewport_width = viewport().width
    local menu = Screens.shell.menu
    local sidebar = if menu == true then SIDEBAR else 0
    -- Mesmos breakpoints do app.gss: padding lateral do `.content` e vão entre
    -- cards.
    local horizontal_padding, card_gap = 64, CARD_GAP
    if viewport_width < 560 then
        horizontal_padding, card_gap = 20, 10
    elseif viewport_width < 900 then
        horizontal_padding, card_gap = 36, 10
    end
    local available_width = viewport_width - sidebar - horizontal_padding
    local columns =
        math.floor((available_width + card_gap) / (CARD_MIN + card_gap))
    return math.max(1, math.min(3, columns)), available_width, card_gap
end

local function grid_cols(): number
    local columns = grid_metrics()
    return columns
end

-- Um card VAZIO que preenche a fileira do grid. Os campos vão como string
-- vazia, não `nil`: em Lua um campo `nil` não existe, e o card recebe o item
-- inteiro por `spread` — um campo ausente é uma prop obrigatória faltando, o
-- que o motor recusa. Como um filler serve às DUAS grades (serviços e
-- projetos), ele carrega a união dos dois contratos.
local FILLER: GridCard = {
    filler = true,
    id = "",
    name = "",
    project = "",
    -- service_card.component.gv
    port = "",
    status_label = "",
    status_color = "",
    has_warm = false,
    has_pending = false,
    warm_label = "",
    warm_color = "",
    warm_reason = "",
    cpu = "",
    mem = "",
    container_name = "",
    container_id = "",
    container_name_full = "",
    container_id_full = "",
    container_extra = "",
    -- project_card.component.gv
    description = "",
    description_short = "",
    description_whole = "",
    description_truncated = false,
    description_popover_key = "",
    service_count = "",
    running_count = "",
    can_delete = false,
}

-- Deployments (aba Deployments). `list` = Vec<DeploymentSummary>. Nomes
-- truncados por Util.column_budgets (o filtro `matches` roda antes, sobre o
-- valor completo — a busca continua casando com o que foi cortado).
function M.deployments(
    deployments: { any }?,
    term: string?,
    service_pairs: { ServicePair }?
): string
    local column_budgets = Util.column_budgets()
    -- O resumo traz só o id do serviço; o do projeto sai dos pares.
    local project_by_service = {}
    for _, pair in ipairs(service_pairs or {}) do
        project_by_service[pair.svc.id] = pair.svc.spec.project_id
    end
    local rows = {}
    for _, deployment_entry in ipairs(deployments or {}) do
        if
            Util.matches(term, {
                deployment_entry.service_name,
                deployment_entry.project_name,
            })
        then
            local deployment = deployment_entry.deployment
            local label, _ = Util.state_label_color(deployment.state)
            table.insert(rows, {
                service = Util.ellipsis(
                    deployment_entry.service_name,
                    column_budgets.svc
                ),
                project = Util.ellipsis(
                    deployment_entry.project_name,
                    column_budgets.proj
                ),
                service_id = deployment.service_id,
                project_id = project_by_service[deployment.service_id] or "",
                state_label = label,
                state_kind = Util.state_kind(deployment.state),
                duration = Time.format_duration(deployment),
                start = Time.date_day_month_hour_minute_second(
                    deployment.started_at
                ),
                -- `sort_key` da coluna INÍCIO
                start_iso = deployment.started_at or "",
            })
        end
    end
    return Util.encode_array(rows)
end

-- Escolhe o container "primário" de um serviço p/ exibir no card: o live,
-- senão o primeiro em execução, senão o primeiro da lista. Devolve (nome,
-- id_curto, extra, nome_completo, id_completo) onde extra é "+N" quando há
-- mais de um container.
local function primary_container(
    service: Types.Service
): (string, string, string, string, string)
    local containers = service.containers or {}
    if #containers == 0 then
        return "—", "", "", "", ""
    end
    local chosen = containers[1]
    for _, container in ipairs(containers) do
        if
            service.live_container_id
            and container.id == service.live_container_id
        then
            chosen = container
            break
        end
        if container.state == "running" and chosen.state ~= "running" then
            chosen = container
        end
    end
    local extra = #containers > 1 and string.format("+%d", #containers - 1)
        or ""
    return chosen.name or "—",
        string.sub(chosen.id or "", 1, 12),
        extra,
        chosen.name or "",
        chosen.id or ""
end

-- Primeira linha não vazia da descrição, cortada para caber no card.
local function description_first_line(description: string?): string
    for line in string.gmatch(description or "", "[^\n]+") do
        local trimmed = string.match(line, "^%s*(.-)%s*$") or ""
        if trimmed ~= "" then
            if utf8.len(trimmed) and (utf8.len(trimmed) :: number) > 90 then
                local cut = utf8.offset(trimmed, 91)
                return string.sub(trimmed, 1, (cut or 91) - 1) .. "…"
            end
            return trimmed
        end
    end
    return ""
end

-- Descrição inteira, aparada: é o que o popover do cartão de serviço mostra.
local function description_whole(description: string?): string
    return string.match(description or "", "^%s*(.-)%s*$") or ""
end

-- Card de serviço (com CPU/mem mesclados de `metrics_by_id[svc.id]`).
local function service_card(
    service: Types.Service,
    project_name: string,
    metrics: MetricsMap?,
    warm: any?,
    pending: boolean?
)
    local status_label, status_color = Util.status_label_color(service.status)
    local cpu, mem = "—", "—"
    local metrics_point = metrics and metrics[service.id]
    if metrics_point then
        cpu = string.format("%.1f%%", metrics_point.cpu_percent or 0)
        mem = Time.format_bytes(metrics_point.mem_used_bytes)
    end
    local container_name, container_id, container_extra, name_full, id_full =
        primary_container(service)
    local warm_label, warm_color = "", "muted"
    if warm ~= nil then
        warm_label, warm_color = Jobs.warm_status(warm)
    end
    local description = description_first_line(service.spec.description)
    local description_whole_text = description_whole(service.spec.description)
    return {
        filler = false,
        can_delete = true,
        -- "Mudança pendente de deploy": um commit do repositório mudou o
        -- serviço (preenchido em handlers/shell/stream.luau::apply_snapshot).
        has_pending = pending and true or false,
        has_warm = warm ~= nil and true or false,
        warm_label = warm_label,
        warm_color = warm_color,
        warm_reason = warm ~= nil and Jobs.warm_reason(warm.reason) or "",
        id = service.id,
        name = service.spec.name,
        description = description,
        -- O cartão mostra a primeira linha cortada; clicar abre um popover com
        -- o texto inteiro (o mesmo mecanismo do cartão de projeto).
        description_whole = description_whole_text,
        description_truncated = description ~= description_whole_text,
        description_popover_key = "service_description_open_" .. service.id,
        project = project_name,
        port = tostring(service.spec.port),
        status_label = status_label,
        status_color = status_color,
        cpu = cpu,
        mem = mem,
        container_name = container_name,
        container_id = container_id,
        container_name_full = name_full,
        container_id_full = id_full,
        container_extra = container_extra,
    }
end

-- Array plano de cards de serviço (para seleção/contagem).
function M.services(
    service_pairs: { ServicePair },
    metrics: MetricsMap?,
    term: string?
): string
    local rows = {}
    for _, pair in ipairs(service_pairs) do
        if Util.matches(term, { pair.svc.spec.name, pair.proj }) then
            table.insert(
                rows,
                service_card(
                    pair.svc,
                    pair.proj,
                    metrics,
                    pair.warm,
                    pair.pending_deploy
                )
            )
        end
    end
    return Util.encode_array(rows)
end

-- Cards de serviço em linhas de N colunas (grid_cols), com filler (glacier
-- não tem grid).
function M.service_rows(
    service_pairs: { ServicePair },
    metrics: MetricsMap?,
    term: string?
): string
    local filtered: { GridCard } = {}
    for _, pair in ipairs(service_pairs) do
        if Util.matches(term, { pair.svc.spec.name, pair.proj }) then
            table.insert(
                filtered,
                service_card(
                    pair.svc,
                    pair.proj,
                    metrics,
                    pair.warm,
                    pair.pending_deploy
                )
            )
        end
    end
    local columns = grid_cols()
    local rows = {}
    local row_start = 1
    while row_start <= #filtered do
        local cards = {}
        local last_card = math.min(row_start + columns - 1, #filtered)
        for card_index = row_start, last_card do
            table.insert(cards, filtered[card_index])
        end
        while #cards < columns do
            table.insert(cards, FILLER)
        end
        table.insert(rows, { cards = cards })
        row_start = row_start + columns
    end
    return Util.encode_array(rows)
end

-- Cards de job em fileiras de N colunas. `rows` é o JSON de
-- `format.job_summaries`; ordena por projeto e nome. `show_owner = false` na
-- aba do projeto.
function M.job_grid(rows_json: string, show_owner: boolean): string
    local jobs = json.decode(rows_json) :: { any }
    table.sort(jobs, function(left: any, right: any): boolean
        local left_key =
            string.lower(tostring(left.project) .. "\0" .. left.name_full)
        local right_key =
            string.lower(tostring(right.project) .. "\0" .. right.name_full)
        return left_key < right_key
    end)
    local columns = grid_cols()
    local rows = {}
    for row_start = 1, #jobs, columns do
        local cards: { any } = {}
        for offset = 0, columns - 1 do
            local job = jobs[row_start + offset]
            if job then
                local description = description_whole(job.description)
                table.insert(cards, {
                    filler = false,
                    id = job.id,
                    name = job.name_full,
                    description = job.description_line,
                    description_whole = description,
                    description_truncated = job.description_line
                        ~= description,
                    description_popover_key = "job_description_open_"
                        .. job.id,
                    owner = if show_owner then job.owner else "",
                    recurrence = job.recurrence,
                    has_recurrence = job.has_recurrence,
                    next_run_at = job.next_run_at,
                    enabled = job.enabled,
                    running = job.running,
                    last_run_id = job.last_run_id,
                    last_run_label = job.last_run_label,
                    last_run_kind = job.last_run_kind,
                    warm_label = job.warm_label,
                    warm_kind = job.warm_kind,
                    warm_reason = job.warm_reason,
                    is_warm = job.is_warm,
                })
            else
                table.insert(cards, { filler = true })
            end
        end
        table.insert(rows, { cards = cards })
    end
    return Util.encode_array(rows)
end

-- Card de projeto, agregando contagem de serviços de `pairs_`.
-- Um ambiente aparece logo depois do projeto de origem (os demais, na ordem
-- de antes).
local function order_with_environments(projects: { any }?): { any }
    local list = projects or {}
    local ordered = {}
    local placed = {}
    for _, origin in ipairs(list) do
        if origin.environment == nil then
            table.insert(ordered, origin)
            placed[origin.id] = true
            for _, environment in ipairs(list) do
                if
                    environment.environment ~= nil
                    and environment.environment.origin_project_id
                        == origin.id
                then
                    table.insert(ordered, environment)
                    placed[environment.id] = true
                end
            end
        end
    end
    for _, project in ipairs(list) do
        if not placed[project.id] then
            table.insert(ordered, project)
        end
    end
    return ordered
end

-- Descrição do card de projeto: o `text` do glacier não corta por linhas nem o
-- Row clipa, então o corte é por caractere — e o orçamento vem da largura real
-- do card (a mesma conta de `grid_metrics`), para caber em DESCRIPTION_LINES
-- linhas em qualquer janela. O texto inteiro fica no popover.
local DESCRIPTION_LINES = 2
local DESCRIPTION_CHAR_PX = 7 -- largura média de um glifo na sans de 13 px
local CARD_HORIZONTAL_PADDING = 36
local function description_budget(): number
    local columns, available_width, card_gap = grid_metrics()
    local card_width = (available_width - card_gap * (columns - 1)) / columns
    local chars_per_line = math.floor(
        (card_width - CARD_HORIZONTAL_PADDING) / DESCRIPTION_CHAR_PX
    )
    return math.max(DESCRIPTION_LINES * 10, chars_per_line * DESCRIPTION_LINES)
end

local function project_card(project: any, service_pairs: { ServicePair })
    local count, running = 0, 0
    for _, pair in ipairs(service_pairs) do
        if pair.svc.spec.project_id == project.id then
            count = count + 1
            if pair.svc.status == "Running" then
                running = running + 1
            end
        end
    end
    local description = project.description or ""
    local budget = description_budget()
    return {
        filler = false,
        id = project.id,
        name = project.name,
        description = description,
        -- O card mostra só o começo (o `text` do glacier não corta por
        -- linhas); quando cortou, clicar abre um popover com o texto inteiro.
        description_short = Util.ellipsis(description, budget),
        description_truncated = (utf8.len(description) or 0) > budget,
        description_popover_key = "project_description_open_" .. project.id,
        service_count = tostring(count),
        running_count = tostring(running),
        can_delete = count == 0,
        environment_label = project.environment and string.format(
            i18n.tr("ambiente: %s"),
            project.environment.name
        ) or "",
    }
end

function M.projects(
    projects: { any }?,
    service_pairs: { ServicePair },
    term: string?
): string
    local rows = {}
    for _, project in ipairs(order_with_environments(projects)) do
        if
            not project.infra_host
            and Util.matches(term, { project.name, project.description or "" })
        then
            table.insert(rows, project_card(project, service_pairs))
        end
    end
    return Util.encode_array(rows)
end

function M.project_rows(
    projects: { any }?,
    service_pairs: { ServicePair },
    term: string?
): string
    local filtered: { GridCard } = {}
    for _, project in ipairs(order_with_environments(projects)) do
        if
            not project.infra_host
            and Util.matches(term, { project.name, project.description or "" })
        then
            table.insert(filtered, project_card(project, service_pairs))
        end
    end
    local columns = grid_cols()
    local rows = {}
    local row_start = 1
    while row_start <= #filtered do
        local cards = {}
        local last_card = math.min(row_start + columns - 1, #filtered)
        for card_index = row_start, last_card do
            table.insert(cards, filtered[card_index])
        end
        while #cards < columns do
            table.insert(cards, FILLER)
        end
        table.insert(rows, { cards = cards })
        row_start = row_start + columns
    end
    return Util.encode_array(rows)
end

-- Linhas Docker (containers gerenciados) derivadas dos serviços, ordenadas.
function M.runtime_rows(service_pairs: { ServicePair }, term: string?): string
    local sorted: { ServicePair } = {}
    for _, pair in ipairs(service_pairs) do
        table.insert(sorted, pair)
    end
    table.sort(sorted, function(left: ServicePair, right: ServicePair)
        return left.svc.spec.name < right.svc.spec.name
    end)
    local rows = {}
    for _, item in ipairs(sorted) do
        if Util.matches(term, { item.svc.spec.name, item.proj }) then
            local label, _ = Util.status_label_color(item.svc.status)
            local container_id = "—"
            if
                item.svc.live_container_id
                and item.svc.live_container_id ~= ""
            then
                container_id =
                    string.sub(item.svc.live_container_id :: string, 1, 12)
            end
            table.insert(rows, {
                name = item.svc.spec.name,
                project = item.proj,
                image = Util.source_summary(item.svc.spec.source),
                container = container_id,
                status_label = label,
                status_kind = Util.status_kind(item.svc.status),
            })
        end
    end
    return Util.encode_array(rows)
end

-- `only_used`: o "Somente em uso" da aba — filtrado aqui porque a tabela
-- (tableview) desenha toda linha que recebe.
function M.runtime_images(
    images: { any }?,
    term: string?,
    only_used: boolean?
): string
    local column_budgets = Util.column_budgets()
    local sorted = {}
    for _, image in ipairs(images or {}) do
        table.insert(sorted, image)
    end
    table.sort(sorted, function(left: any, right: any)
        return table.concat(left.tags or {}, ",")
            < table.concat(right.tags or {}, ",")
    end)
    local rows = {}
    for _, image in ipairs(sorted) do
        local tags_text = table.concat(image.tags or {}, " ")
        local in_use = (image.containers or 0) > 0
        if
            Util.matches(
                term,
                { tags_text, image.project or "", image.service or "" }
            ) and (in_use or not only_used)
        then
            -- Trunca por caractere (não por palavra): uma tag sem espaços mais
            -- longa que a coluna estoura e sobrepõe as vizinhas (o Row não
            -- clipa filhos) — mesmo caso do sha256 em runtime_containers.
            local tags = (#(image.tags or {}) == 0) and "<none>"
                or Util.ellipsis(
                    table.concat(image.tags, ", "),
                    column_budgets.svc
                )
            local image_id = image.id or ""
            image_id = string.gsub(image_id, "^sha256:", "")
            table.insert(rows, {
                id = string.sub(image_id, 1, 12),
                -- sem "sha256:" (o `:` quebraria a ação nome:sufixo)
                id_full = image_id,
                tags = tags,
                size = Time.format_bytes(image.size_bytes),
                -- Crus, para o `sort_key` da coluna: "1.2 GB" e "08/10 14:03"
                -- não ordenam como texto.
                size_bytes = image.size_bytes or 0,
                created_iso = image.created or "",
                created = Time.date_day_month_hour_minute(image.created),
                project = image.project or "—",
                service = image.service or "—",
                -- "PROJETO / SERVIÇO" já combinado e truncado pra col_proj (o
                -- template exibe {i.owner}; project/service ficam pra ações).
                owner = Util.ellipsis(
                    (image.project or "—")
                        .. " / "
                        .. (image.service or "—"),
                    column_budgets.proj
                ),
                in_use_label = in_use and i18n.tr("EM USO")
                    or i18n.tr("SEM USO"),
                in_use_kind = Util.in_use_kind(in_use),
                in_use = in_use,
            })
        end
    end
    return Util.encode_array(rows)
end

function M.runtime_volumes(
    volumes: { any }?,
    term: string?,
    only_used: boolean?,
    only_orphan: boolean?
): string
    local column_budgets = Util.column_budgets()
    local sorted = {}
    for _, volume in ipairs(volumes or {}) do
        table.insert(sorted, volume)
    end
    table.sort(sorted, function(left: any, right: any)
        return left.name < right.name
    end)
    local rows = {}
    for _, item in ipairs(sorted) do
        if
            Util.matches(term, { item.name, item.driver })
            and (item.in_use or not only_used)
            and (item.orphan_of ~= nil or not only_orphan)
        then
            -- Dono (abstração Volume): o serviço, ou de quem era quando o
            -- serviço foi apagado.
            local owner_label = "—"
            if item.service then
                owner_label = item.service
                if item.project then
                    owner_label = owner_label .. " (" .. item.project .. ")"
                end
                if item.has_backup_policy then
                    owner_label = owner_label .. " · backup"
                end
            elseif item.orphan_of then
                owner_label =
                    string.format(i18n.tr("órfão: %s"), item.orphan_of)
            end
            table.insert(rows, {
                owner_label = owner_label,
                is_orphan = item.orphan_of ~= nil,
                -- Não traduzido: o template decide o botão Remover por aqui
                -- (comparar com o rótulo "SEM USO" falhava em inglês).
                in_use = item.in_use == true,
                -- Nome truncado só pra exibição; a ação de remover usa v.name
                -- completo via `name_full`.
                name = Util.ellipsis(item.name, column_budgets.svc),
                name_full = item.name,
                driver = item.driver,
                mountpoint = item.mountpoint,
                size = (item.size_bytes and item.size_bytes >= 0)
                        and Time.format_bytes(item.size_bytes)
                    or "—",
                size_bytes = item.size_bytes or -1,
                in_use_label = item.in_use and i18n.tr("EM USO")
                    or i18n.tr("SEM USO"),
                in_use_kind = Util.in_use_kind(item.in_use),
            })
        end
    end
    return Util.encode_array(rows)
end

function M.runtime_networks(
    networks: { any }?,
    term: string?,
    only_used: boolean?
): string
    local column_budgets = Util.column_budgets()
    local sorted = {}
    for _, network in ipairs(networks or {}) do
        table.insert(sorted, network)
    end
    table.sort(sorted, function(left: any, right: any)
        return left.name < right.name
    end)
    local rows = {}
    for _, item in ipairs(sorted) do
        if
            Util.matches(term, { item.name, item.project or "" })
            and (item.in_use or not only_used)
        then
            table.insert(rows, {
                name = Util.ellipsis(item.name, column_budgets.svc),
                id_full = item.id or "",
                driver = item.driver,
                scope = item.scope,
                project = Util.ellipsis(
                    item.project or "—",
                    column_budgets.proj
                ),
                containers = tostring(item.container_count or 0),
                in_use_label = item.in_use and i18n.tr("EM USO")
                    or i18n.tr("SEM USO"),
                in_use_kind = Util.in_use_kind(item.in_use),
                in_use = item.in_use == true,
            })
        end
    end
    return Util.encode_array(rows)
end

-- Containers do host (RuntimeContainerInfo): todos, rodando + parados.
-- `can_remove`
-- só nos parados (o Docker recusa remover um rodando sem force). `owner`
-- mostra projeto/serviço quando atribuído (label rustploy.service_id), senão
-- "rustploy" (managed) ou "—".
function M.runtime_containers(containers: { any }?, term: string?): string
    local column_budgets = Util.column_budgets()
    local sorted = {}
    for _, container in ipairs(containers or {}) do
        table.insert(sorted, container)
    end
    table.sort(sorted, function(left: any, right: any)
        return (left.name or "") < (right.name or "")
    end)
    local rows = {}
    for _, item in ipairs(sorted) do
        if
            Util.matches(term, {
                item.name,
                item.image,
                item.state,
                item.project or "",
                item.service or "",
                item.removed_in_git or "",
            })
        then
            local label, kind = Util.container_state(item.state)
            -- O órfão ("removido no git": o serviço sumiu do estado por um
            -- commit externo) é dito como tal; ver
            -- presentation/state_git.luau.
            local owner = StateGit.container_owner(item)
            local is_orphan = item.removed_in_git ~= nil
                and item.removed_in_git ~= ""
            -- A referência da imagem vira `sha256:<digest>` quando a tag
            -- original some (imagem removida/reconstruída) — sem espaços, não
            -- quebra linha e, sem truncar, estoura a coluna e sobrepõe as
            -- vizinhas (o Row não clipa filhos). Tira o prefixo redundante
            -- (igual a runtime_images) e trunca por caractere (Util.ellipsis,
            -- não por palavra).
            local image = item.image or "—"
            image = string.gsub(image, "^sha256:", "")
            table.insert(rows, {
                id_full = item.id or "",
                id = string.sub(item.id or "", 1, 12),
                name = Util.ellipsis(item.name or "—", column_budgets.svc),
                image = Util.ellipsis(image, column_budgets.img),
                owner = Util.ellipsis(owner, column_budgets.state),
                state_label = label,
                state_kind = kind,
                can_remove = Util.container_stopped(item.state),
                -- Só o órfão que ainda roda oferece "Parar" (depois,
                -- "Remover").
                can_stop = is_orphan and item.state == "running",
            })
        end
    end
    return Util.encode_array(rows)
end

-- Ingress: uma linha por rota de domínio (não filtrado pela busca). Retorna
-- (json, count).
function M.ingress(service_pairs: { ServicePair }): (string, number)
    local column_budgets = Util.column_budgets()
    local rows = {}
    for _, pair in ipairs(service_pairs) do
        local spec = pair.svc.spec
        local port = spec.port
        for _, route in ipairs(Util.domain_routes(spec)) do
            if route.domain and string.gsub(route.domain, "%s", "") ~= "" then
                local scheme = route.tls and "https" or "http"
                local route_port = route.port or port
                table.insert(rows, {
                    domain = Util.ellipsis(route.domain, column_budgets.svc),
                    url = scheme .. "://" .. route.domain,
                    service = Util.ellipsis(spec.name, column_budgets.proj),
                    service_id = pair.svc.id,
                    project = pair.proj,
                    upstream = ":" .. tostring(route_port),
                    tls = route.tls and "TLS" or "—",
                })
            end
        end
    end
    return Util.encode_array(rows), #rows
end

-- Portas TCP de host: uma linha por porta TCP de cada serviço (a lista
-- `tcp_ports`, ou o `host_port` legado) — exposição direta de porta TCP no
-- host, independente das rotas HTTP de domínio acima (um serviço pode ter as
-- duas, só uma, ou nenhuma). Não filtrado pela busca (mesma convenção de
-- `M.ingress`).
--
-- `api_url` (a conexão atual) dá o host da URL das portas com HTTPS.
function M.host_ports(
    service_pairs: { ServicePair },
    api_url: string?
): (string, number)
    local column_budgets = Util.column_budgets()
    local rows = {}
    for _, pair in ipairs(service_pairs) do
        local spec = pair.svc.spec
        for _, route in ipairs(Util.tcp_routes(spec)) do
            local container_port = tostring(route.container_port or spec.port)
            local url = Util.tcp_url(api_url, route)
            if route.label and route.label ~= "" then
                container_port = container_port .. " (" .. route.label .. ")"
            end
            table.insert(rows, {
                service = Util.ellipsis(spec.name, column_budgets.svc),
                service_id = pair.svc.id,
                project = Util.ellipsis(pair.proj, column_budgets.proj),
                project_id = spec.project_id,
                host_port = tostring(route.host_port),
                host_port_n = route.host_port,
                container_port = container_port,
                -- HTTPS feito pelo daemon na entrada (TcpPortRoute.tls);
                -- ausente = repasse puro.
                tls = if route.tls == true then "HTTPS" else "—",
                -- https://<host do daemon>:<porta>; vazio no repasse puro.
                url = url,
                -- O que a coluna TLS mostra: a URL, ou "HTTPS"/"—".
                tls_url = if url ~= ""
                    then url
                    elseif route.tls == true then "HTTPS"
                    else "—",
            })
        end
    end
    table.sort(rows, function(left: any, right: any)
        return left.host_port_n < right.host_port_n
    end)
    return Util.encode_array(rows), #rows
end

-- Monitoring: uma linha por serviço COM métricas vivas.
function M.monitoring(
    service_pairs: { ServicePair },
    metrics: MetricsMap?
): string
    local column_budgets = Util.column_budgets()
    local rows = {}
    for _, pair in ipairs(service_pairs) do
        local metrics_point = metrics and metrics[pair.svc.id]
        if metrics_point then
            table.insert(rows, {
                name = Util.ellipsis(pair.svc.spec.name, column_budgets.svc),
                service_id = pair.svc.id,
                project = Util.ellipsis(pair.proj, column_budgets.proj),
                project_id = pair.svc.spec.project_id,
                cpu = string.format("%.1f%%", metrics_point.cpu_percent or 0),
                mem = Time.format_bytes(metrics_point.mem_used_bytes),
                rx = Time.format_bytes(metrics_point.net_rx_bytes),
                tx = Time.format_bytes(metrics_point.net_tx_bytes),
                -- Crus, para o `sort_key` das colunas (o texto não ordena).
                cpu_n = metrics_point.cpu_percent or 0,
                mem_n = metrics_point.mem_used_bytes or 0,
                rx_n = metrics_point.net_rx_bytes or 0,
                tx_n = metrics_point.net_tx_bytes or 0,
            })
        end
    end
    return Util.encode_array(rows)
end

local DEPLOY_STEPS = {
    { label = "Fila", states = { "Pending" } },
    { label = "Checks", states = { "PreDeployCheck" } },
    { label = "Deps", states = { "ResolvingDeps" } },
    {
        label = "Obter",
        states = {
            "PullingImage",
            "CloningRepo",
            "BuildingImage",
            "ComposingUp",
        },
    },
    { label = "Staging", states = { "Staging" } },
    { label = "Health", states = { "HealthcheckPolling" } },
    { label = "Swap", states = { "SwappingIn", "Draining", "Promoting" } },
    { label = "Live", states = { "Live" } },
}

local STEP_ICON =
    { done = "✓ ", current = "● ", failed = "✕ ", pending = "○ " }

local function deploy_step_index(state: any): number
    for index, step in ipairs(DEPLOY_STEPS) do
        if table.find(step.states, state) then
            return index
        end
    end
    return 0
end

local function deploy_stepper(info: any): { any }
    local state = info.state
    local current_step = deploy_step_index(state)
    local failed = 0
    if state == "Live" or state == "Stopped" or state == "Pruning" then
        current_step = #DEPLOY_STEPS + 1
    elseif state == "Failed" or state == "RollingBack" then
        local log = info.states or {}
        for index = #log, 1, -1 do
            local step_index = deploy_step_index(log[index].from)
            if step_index > 0 then
                failed = step_index
                break
            end
        end
        current_step = failed
    end
    local out = {}
    for index, step in ipairs(DEPLOY_STEPS) do
        local status = "pending"
        if index == failed then
            status = "failed"
        elseif index < current_step then
            status = "done"
        elseif index == current_step then
            status = "current"
        end
        table.insert(out, {
            text = STEP_ICON[status] .. i18n.tr(step.label),
            status = status,
        })
    end
    return out
end

local function iso_to_epoch_seconds(iso_timestamp: string?): number
    local year_s, month_s, day_s, hour_s, min_s, sec_s = string.match(
        iso_timestamp or "",
        "^(%d+)-(%d+)-(%d+)T(%d+):(%d+):(%d+)"
    )
    if not year_s then
        return 0
    end
    return os.time({
        year = tonumber(year_s),
        month = tonumber(month_s),
        day = tonumber(day_s),
        hour = tonumber(hour_s),
        min = tonumber(min_s),
        sec = tonumber(sec_s),
    } :: any)
end

function M.deploy_engine_detail(info: any): string
    local log = info.states or {}
    local rows = {}
    for index, transition in ipairs(log) do
        local last = index == #log
        local duration = "—"
        if index < #log then
            duration = Time.format_seconds(
                math.max(
                    0,
                    iso_to_epoch_seconds(log[index + 1].at)
                        - iso_to_epoch_seconds(transition.at)
                )
            )
        elseif not Util.deploy_state_terminal(transition.to) then
            duration = Time.format_seconds(info.current_state_secs)
        end
        local kind = "ok"
        if transition.to == "Failed" then
            kind = "bad"
        elseif last and info.state == transition.to then
            kind = "info"
        end
        table.insert(rows, {
            label = transition.to,
            kind = kind,
            dur = duration,
            msg = Util.short_reason(transition.message),
        })
    end
    return Util.encode_array(rows)
end

function M.deploy_engine_detail_steps(info: any): string
    return Util.encode_array(deploy_stepper(info))
end

-- O resumo do Deploy Engine traz só o id do serviço; o do projeto (link da
-- coluna PROJETO) sai dos pares.
local function project_by_service_id(
    service_pairs: { ServicePair }?
): { [string]: string }
    local map = {}
    for _, pair in ipairs(service_pairs or {}) do
        map[pair.svc.id] = pair.svc.spec.project_id
    end
    return map
end

-- A fila do Deploy Engine tem deploys, execuções de job e aquecimentos de job.
-- Os dois últimos levam um selo antes do nome; só o deploy tem o detalhe por
-- etapas.
local function item_label(info: any, budget: number): string
    local name = info.service_name
    if info.kind == "Job" then
        name = "[" .. i18n.tr("job") .. "] " .. name
    elseif info.kind == "Warm" then
        name = "[" .. i18n.tr("aquecimento") .. "] " .. name
    end
    return Util.ellipsis(name, budget)
end

-- Deploy Engine: "Executando agora".
function M.deploy_engine_active(
    active: { any }?,
    service_pairs: { ServicePair }?
): string
    local column_budgets = Util.column_budgets()
    local project_by_service = project_by_service_id(service_pairs)
    local rows = {}
    for _, info in ipairs(active or {}) do
        local is_deploy = info.kind == nil or info.kind == "Deploy"
        local label, _ = Util.state_label_color(info.state)
        if not is_deploy then
            -- Job e aquecimento não passam pelas etapas do deploy.
            label = i18n.tr("RUNNING")
        end
        table.insert(rows, {
            service = item_label(info, column_budgets.svc),
            is_deploy = is_deploy,
            project = Util.ellipsis(info.project_name, column_budgets.proj),
            project_id = project_by_service[info.service_id] or "",
            state_label = label,
            state_kind = Util.state_kind(info.state),
            steps = if is_deploy then deploy_stepper(info) else {},
            total = Time.format_seconds(info.elapsed_secs),
            phase = Time.format_seconds(info.current_state_secs),
            service_id = info.service_id,
            deployment_id = info.deployment_id,
        })
    end
    return Util.encode_array(rows)
end

-- Deploy Engine: "Na fila" (deploys esperando; o primeiro é o próximo a
-- rodar). Inclui deployment_id (para cancelar/promover) e uma posição 1-based.
function M.deploy_engine_queued(
    queued: { any }?,
    service_pairs: { ServicePair }?
): string
    local column_budgets = Util.column_budgets()
    local project_by_service = project_by_service_id(service_pairs)
    local rows = {}
    for index, info in ipairs(queued or {}) do
        table.insert(rows, {
            deployment_id = info.deployment_id,
            pos = tostring(index),
            service_id = info.service_id,
            service = item_label(info, column_budgets.svc),
            project = Util.ellipsis(info.project_name, column_budgets.proj),
            project_id = project_by_service[info.service_id] or "",
        })
    end
    return Util.encode_array(rows)
end

-- Deploy Engine: "Histórico 24h".
function M.deploy_engine_recent(
    recent: { any }?,
    service_pairs: { ServicePair }?
): string
    local column_budgets = Util.column_budgets()
    local project_by_service = project_by_service_id(service_pairs)
    local rows = {}
    for _, info in ipairs(recent or {}) do
        local label, _ = Util.state_label_color(info.state)
        local icon = "○"
        if info.state == "Live" then
            icon = "✓"
        elseif info.state == "Failed" then
            icon = "✕"
        end
        table.insert(rows, {
            icon = icon,
            service_id = info.service_id,
            service = item_label(info, column_budgets.svc),
            project = Util.ellipsis(info.project_name, column_budgets.proj),
            project_id = project_by_service[info.service_id] or "",
            state_label = label,
            state_kind = Util.state_kind(info.state),
            duration = Time.format_seconds(info.elapsed_secs),
            start = Time.time_hms(info.started_at),
            -- Crus, para o `sort_key` das colunas DURAÇÃO e INÍCIO.
            elapsed_secs = info.elapsed_secs or 0,
            start_iso = info.started_at or "",
        })
    end
    return Util.encode_array(rows)
end

return M
