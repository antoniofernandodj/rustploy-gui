--!strict
--!nolint FunctionUnused
-- handlers/projects/environments.luau — aba Ambientes do projeto
-- (shell/project_environments.component.gv). Num projeto de origem: a lista de
-- ambientes e "Criar ambiente". Num ambiente: a comparação com a origem e,
-- por serviço, Promover para a origem / Trazer da origem. Ver
-- docs/arquivo/plano-releases-ambientes-rotas-volumes.md §2.

local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")

local M = {}

-- Os pares da última comparação, por posição: os botões mandam o índice
-- (o dispatch nome:sufixo leva um argumento só).
local environment_pairs: { any } = {}
local environment_comparison: any = nil

function M.open_project_record(): any
    local snap = State.snap
    if not snap then
        return nil
    end
    for _, project in ipairs(snap.projects or {}) do
        if project.id == Stores.selection_project.selected_project_id then
            return project
        end
    end
    return nil
end

local function release_label(number: number?): string
    if number == nil then
        return "—"
    end
    return "v" .. tostring(number)
end

-- O que a tela diz quando um par não tem botão (ou o que o botão vai fazer).
local function note_label(note: string?): string
    if note == "compose" then
        return i18n.tr(
            "Stack Compose: não há uma imagem só para levar. Faça o deploy em "
                .. "cada ambiente."
        )
    elseif note == "no_release_anywhere" then
        return i18n.tr(
            "Nenhum dos dois lados tem uma release no ar. Faça um deploy em "
                .. "um deles."
        )
    elseif note == "no_release_in_origin" then
        return i18n.tr(
            "A origem não tem uma release no ar: só dá para promover daqui "
                .. "para lá."
        )
    elseif note == "no_release_here" then
        return i18n.tr(
            "Este ambiente ainda não tem deploy: traga a versão da origem ou "
                .. "faça um deploy."
        )
    elseif note == "running_without_release" then
        return i18n.tr(
            "No ar desde antes das releases: ao levar, a imagem que está "
                .. "rodando vira a release."
        )
    end
    return ""
end

local function change_rows(changes: { any }?): { any }
    local rows = {}
    for _, change: any in ipairs(changes or {}) do
        table.insert(rows, {
            text = change.field
                .. ": "
                .. (change.before or "—")
                .. " → "
                .. (change.after or "—"),
        })
    end
    return rows
end

function M.load(): ()
    local api = State.api
    local project = M.open_project_record()
    if not api or not project then
        return
    end
    if project.environment ~= nil then
        Stores.project_environments.set { environment_is_environment = true }
        local compare_ok, compare_response = api:rpc {
            EnvironmentCompare = { project_id = project.id },
        }
        if not compare_ok or not compare_response.EnvironmentComparison then
            Stores.project_environments.set {
                environment_compare_title = tostring(compare_response),
                environment_pairs = json.array({}),
            }
            return
        end
        environment_comparison = compare_response.EnvironmentComparison
        environment_pairs = environment_comparison.services or {}
        State.session.environment_origin_project_id =
            environment_comparison.origin_project_id
        State.session.environment_here_project_id = project.id
        State.session.environment_here_name = project.environment.name
        Stores.project_environments.set {
            environment_compare_title = string.format(
                i18n.tr("Ambiente %s, comparado com %s"),
                project.environment.name,
                environment_comparison.origin_project_name
            ),
        }
        local rows = {}
        for index, pair in ipairs(environment_pairs) do
            local both_released = pair.origin_release_number ~= nil
                and pair.environment_release_number ~= nil
            table.insert(rows, {
                index = tostring(index),
                service_name = pair.service_name,
                releases_label = string.format(
                    i18n.tr("origem %s · aqui %s"),
                    release_label(pair.origin_release_number),
                    release_label(pair.environment_release_number)
                ),
                -- "imagens diferentes" só quando os dois lados têm imagem.
                image_label = if pair.same_image
                    then i18n.tr("mesma imagem")
                    elseif both_released then i18n.tr(
                        "imagens diferentes"
                    )
                    else "",
                image_class = if pair.same_image
                    then "u-ok"
                    elseif both_released then "u-warn"
                    else "none",
                note_label = note_label(pair.note),
                changes = json.array(change_rows(pair.changes)),
                can_promote = pair.can_promote_to_origin == true,
                can_bring = pair.can_bring_from_origin == true,
            })
        end
        Stores.project_environments.set {
            environment_pairs = json.array(rows),
            environment_project_env_count = #(
                    environment_comparison.project_env_changes or {}
                ),
        }
        Stores.project_environments.set {
            environment_project_env_rows = json.encode(
                json.array(
                    change_rows(environment_comparison.project_env_changes)
                )
            ),
        }
        local only = {}
        if #(environment_comparison.only_in_origin or {}) > 0 then
            table.insert(
                only,
                string.format(
                    i18n.tr("só na origem: %s"),
                    table.concat(environment_comparison.only_in_origin, ", ")
                )
            )
        end
        if #(environment_comparison.only_in_environment or {}) > 0 then
            table.insert(
                only,
                string.format(
                    i18n.tr("só aqui: %s"),
                    table.concat(
                        environment_comparison.only_in_environment,
                        ", "
                    )
                )
            )
        end
        Stores.project_environments.set {
            environment_only_label = table.concat(only, " · "),
        }
    else
        Stores.project_environments.set { environment_is_environment = false }
        local list_ok, list_response = api:rpc {
            EnvironmentList = { project_id = project.id },
        }
        local rows = {}
        if list_ok and list_response.Environments then
            for _, environment in ipairs(list_response.Environments) do
                table.insert(rows, {
                    project_id = environment.project_id,
                    project_name = environment.project_name,
                    name = environment.name,
                })
            end
        end
        Stores.project_environments.set {
            environment_list = json.encode(json.array(rows)),
        }
    end
end

function M.promote(index_text: string, direction: string): ()
    local api = State.api
    local pair = environment_pairs[tonumber(index_text) or 0]
    local comparison = environment_comparison
    local project = M.open_project_record()
    if not api or not pair or not comparison or not project then
        return
    end
    local from_id, to_id, number, target
    if direction == "origin" then
        from_id, to_id = pair.environment_service_id, pair.origin_service_id
        number, target =
            pair.environment_release_number, comparison.origin_project_name
    else
        from_id, to_id = pair.origin_service_id, pair.environment_service_id
        number, target = pair.origin_release_number, project.name
    end
    -- Sem número: o lado de origem está no ar desde antes das releases.
    local version = if number == nil
        then i18n.tr("versão no ar")
        else release_label(number)
    local confirmed = confirm {
        title = string.format(
            i18n.tr("Levar a %s de %s para %s?"),
            version,
            pair.service_name,
            target
        ),
        message = i18n.tr(
            "O destino faz o deploy da mesma imagem, sem build. A "
                .. "configuração "
                .. "dele (variáveis, réplicas, domínios) não muda."
        ),
        confirm_label = i18n.tr("Fazer o deploy"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    local promote_ok, promote_response = api:rpc_checked {
        EnvironmentPromote = {
            from_service_id = from_id,
            to_service_id = to_id,
        },
    }
    if promote_ok then
        toast {
            message = string.format(
                i18n.tr("deploy de %s iniciado"),
                pair.service_name
            ),
            kind = "success",
        }
    else
        toast { message = tostring(promote_response), kind = "error" }
    end
end

-- ── Destruir ambiente ──────────────────────────────────────────────────────
-- Painel com o nome digitado como confirmação (e a escolha dos dados). Abre de
-- dentro do ambiente ou de uma linha da lista da origem.

return M
