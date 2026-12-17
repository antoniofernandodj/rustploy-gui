--!strict
--!nolint FunctionUnused
-- handlers/projects/environments.luau — aba Ambientes do projeto
-- (shell/project_environments.component.gv). Num projeto de origem: a lista de
-- ambientes e "Criar ambiente". Num ambiente: a comparação com a origem e,
-- por serviço, Promover para a origem / Trazer da origem. Ver
-- docs/arquivo/plano-releases-ambientes-rotas-volumes.md §2.

local Protocol = require("../../types/protocol")
local SnapshotTypes = require("../../types/snapshot")
local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")

local M = {}

-- Os pares da última comparação, por posição: os botões mandam o índice
-- (o dispatch nome:sufixo leva um argumento só).
local environment_pairs: { Protocol.EnvironmentServicePair } = {}
local environment_comparison: Protocol.EnvironmentComparison? = nil

function M.open_project_record(): SnapshotTypes.SnapshotProject?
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

local function change_rows(
    changes: { Protocol.ReleaseChange }?
): { { text: string } }
    local rows = {}
    for _, change in ipairs(changes or {}) do
        table.insert(rows, {
            text = string.format(
                "%s: %s → %s",
                change.field,
                change.before or "—",
                change.after or "—"
            ),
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
        local response, problem = api:fetch {
            EnvironmentCompare = { project_id = project.id },
        }
        local comparison = response and response.EnvironmentComparison
        if not comparison then
            Stores.project_environments.set {
                environment_compare_title = problem or "",
                environment_pairs = json.array({}),
            }
            return
        end
        environment_comparison = comparison
        environment_pairs = comparison.services
        State.session.environment_origin_project_id =
            comparison.origin_project_id
        State.session.environment_here_project_id = project.id
        State.session.environment_here_name = project.environment.name
        Stores.project_environments.set {
            environment_compare_title = string.format(
                i18n.tr("Ambiente %s, comparado com %s"),
                project.environment.name,
                comparison.origin_project_name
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
                    comparison.project_env_changes or {}
                ),
        }
        Stores.project_environments.set {
            environment_project_env_rows = json.encode(
                json.array(change_rows(comparison.project_env_changes))
            ),
        }
        local only = {}
        local only_in_origin = comparison.only_in_origin or {}
        if #only_in_origin > 0 then
            table.insert(
                only,
                string.format(
                    i18n.tr("só na origem: %s"),
                    table.concat(only_in_origin, ", ")
                )
            )
        end
        local only_in_environment = comparison.only_in_environment or {}
        if #only_in_environment > 0 then
            table.insert(
                only,
                string.format(
                    i18n.tr("só aqui: %s"),
                    table.concat(only_in_environment, ", ")
                )
            )
        end
        Stores.project_environments.set {
            environment_only_label = table.concat(only, " · "),
        }
    end
end

-- Leva a versão no ar de um lado do par para o outro, depois de confirmar.
local function send(
    pair: Protocol.EnvironmentServicePair,
    direction: string,
    origin_name: string,
    environment_name: string
): ()
    local api = State.api
    if not api then
        return
    end
    local from_id, to_id, number, target
    if direction == "origin" then
        from_id, to_id = pair.environment_service_id, pair.origin_service_id
        number, target = pair.environment_release_number, origin_name
    else
        from_id, to_id = pair.origin_service_id, pair.environment_service_id
        number, target = pair.origin_release_number, environment_name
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
    local _, problem = api:fetch {
        EnvironmentPromote = {
            from_service_id = from_id,
            to_service_id = to_id,
        },
    }
    if not problem then
        toast {
            message = string.format(
                i18n.tr("deploy de %s iniciado"),
                pair.service_name
            ),
            kind = "success",
        }
    else
        toast { message = problem, kind = "error" }
    end
end

--- Promover ou Trazer, na janela Comparar: o par pela posição na lista.
function M.promote(index_text: string, direction: string): ()
    local pair = environment_pairs[tonumber(index_text) or 0]
    local project = M.open_project_record()
    if pair and environment_comparison and project then
        send(
            pair,
            direction,
            environment_comparison.origin_project_name,
            project.name
        )
    end
end

--- Promover ou Trazer pelo menu de um serviço do ambiente.
function M.promote_service(
    environment_id: string,
    service_id: string,
    direction: string
): ()
    local api = State.api
    if not api then
        return
    end
    local response, problem = api:fetch {
        EnvironmentCompare = { project_id = environment_id },
    }
    local comparison = response and response.EnvironmentComparison
    if not comparison then
        toast { message = problem or "", kind = "error" }
        return
    end
    for _, pair in ipairs(comparison.services) do
        if pair.environment_service_id == service_id then
            local allowed = if direction == "origin"
                then pair.can_promote_to_origin
                else pair.can_bring_from_origin
            if allowed == true then
                send(
                    pair,
                    direction,
                    comparison.origin_project_name,
                    comparison.environment_name
                )
                return
            end
            local reason = note_label(pair.note)
            toast {
                message = if reason ~= ""
                    then reason
                    else i18n.tr("Não há versão para levar."),
                kind = "warning",
            }
            return
        end
    end
    toast {
        message = i18n.tr("Este serviço não tem par na origem."),
        kind = "warning",
    }
end

--- Cria um ambiente (uma cópia do projeto). Devolve o id dele.
function M.create(project_id: string, name: string): string?
    local api = State.api
    if not api then
        return nil
    end
    local response, problem = api:fetch {
        EnvironmentCreate = { project_id = project_id, name = name },
    }
    if not response then
        toast { message = problem or "", kind = "error" }
        return nil
    end
    toast {
        message = string.format(i18n.tr("ambiente %s criado"), name),
        kind = "success",
    }
    return if response.Project then response.Project.id else nil
end

--- Abre a confirmação de destruir (o nome digitado e a escolha dos dados).
function M.open_destroy(project_id: string, name: string): ()
    Stores.project_environments.set { environment_destroy_open = true }
    Stores.project_environments.set(
        "environment_destroy_session",
        (
            tonumber(Stores.project_environments.environment_destroy_session)
            or 0
        ) + 1
    )
    State.session.environment_destroy_project_id = project_id
    Stores.project_environments.set("environment_destroy_name", name)
    Stores.destroy_environment.set {
        environment_destroy_title = string.format(
            i18n.tr("Destruir o ambiente %s"),
            name
        ),
        environment_destroy_hint = string.format(
            i18n.tr(
                "Para e apaga todos os serviços, jobs e rotas deste ambiente, "
                    .. "e o projeto. A origem não é tocada. Para confirmar, "
                    .. "digite o nome do ambiente: %s"
            ),
            name
        ),
    }
end

return M
