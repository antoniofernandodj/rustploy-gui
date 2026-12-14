--!strict
-- containers.vm.luau — Runtime > Containers: limpar os parados, parar e
-- remover um container. A conversa com o daemon está em domain/runtime_api; o
-- resultado aparece em `Stores.containers_shared.runtime_message`
-- (compartilhado pelas abas do Runtime).

local Protocol = require("../../../scripts/types/protocol")
local Stores = require("../../../scripts/infra/screen_stores")
local function api()
    return require("../../../scripts/infra/state").api
end

local function runtime_api()
    return require("../../../scripts/domain/runtime_api")
end

local function confirmed(
    title: string,
    message: string,
    label: string
): boolean
    return confirm {
        title = title,
        message = message,
        confirm_label = label,
        destructive = true,
    }
end

-- Remoção individual: refresca na hora para a linha sumir sem esperar o
-- snapshot de 2s. O Docker recusa o que está em uso (sem force); o erro volta
-- em runtime_message.
local function removed(response: Protocol.ResponseFields?, problem: string?)
    if response then
        Stores.containers_shared.set { runtime_message = i18n.tr("removido") }
        require("../../../scripts/handlers/shell/stream").refresh_now()
    else
        Stores.containers_shared.set {
            runtime_message = i18n.tr("erro: ") .. tostring(problem),
        }
    end
end

local function pruned(response: Protocol.ResponseFields?, problem: string?)
    if response and response.PruneResult then
        Stores.containers_shared.set {
            runtime_message = string.format(
                i18n.tr("removidos: %d · %s liberados"),
                response.PruneResult.count or 0,
                require("../../../scripts/presentation/format").format_bytes(
                    response.PruneResult.reclaimed_bytes
                )
            ),
        }
    elseif response then
        Stores.containers_shared.set {
            runtime_message = i18n.tr("limpeza concluída"),
        }
    else
        Stores.containers_shared.set {
            runtime_message = i18n.tr("erro: ") .. tostring(problem),
        }
    end
end

local State = require("../../../scripts/infra/state")
local format = require("../../../scripts/presentation/format")

-- A lista vem do snapshot: o `rev` (a revisão dele) reinicia o estado e o
-- `init` a refaz.
local function rows(): string
    local snap = State.snap
    if not snap then
        return "[]"
    end
    return format.runtime_containers(
        snap.runtime_containers,
        State.search_term
    )
end

return {
    store = Stores.of(
        Stores.containers_shared,
        Stores.executando_shared,
        Stores.containers_shared_2,
        Stores.table_sort
    ),
    state = { runtime_containers = "[]" },
    reset_on = { "rev" },
    init = function(vm: HomeRuntimeContainersVm)
        vm.runtime_containers = rows()
    end,
    commands = {
        runtime_prune_containers = function(_vm: HomeRuntimeContainersVm)
            if
                not confirmed(
                    i18n.tr("Limpar containers parados?"),
                    i18n.tr(
                        "Todos os containers parados serão removidos (docker "
                            .. "container prune). Ação irreversível."
                    ),
                    i18n.tr("Limpar")
                )
            then
                return
            end
            local client = api()
            if not client then
                return
            end
            Stores.containers_shared.set {
                runtime_message = i18n.tr("removendo containers parados…"),
            }
            pruned(runtime_api().prune_containers(client))
        end,
        runtime_remove_container = function(
            _vm: HomeRuntimeContainersVm,
            container_id: string
        )
            if
                not confirmed(
                    i18n.tr("Remover container?"),
                    i18n.tr(
                        "O container parado será removido (docker rm). Ação "
                            .. "irreversível."
                    ),
                    i18n.tr("Remover")
                )
            then
                return
            end
            local client = api()
            if not client then
                return
            end
            Stores.containers_shared.set {
                runtime_message = i18n.tr("removendo container…"),
            }
            removed(runtime_api().remove_container(client, container_id))
        end,
        -- Depois de parar, o botão Remover fica disponível.
        runtime_stop_container = function(
            _vm: HomeRuntimeContainersVm,
            container_id: string
        )
            if
                not confirmed(
                    i18n.tr("Parar container?"),
                    i18n.tr(
                        "O container será parado (docker stop). Se for de um "
                            .. "serviço, ele fica fora do ar até o próximo "
                            .. "deploy."
                    ),
                    i18n.tr("Parar")
                )
            then
                return
            end
            local client = api()
            if not client then
                return
            end
            Stores.containers_shared.set {
                runtime_message = i18n.tr("parando container…"),
            }
            local response, problem =
                runtime_api().stop_container(client, container_id)
            if response then
                Stores.containers_shared.set {
                    runtime_message = i18n.tr("parado"),
                }
                require("../../../scripts/handlers/shell/stream").refresh_now()
            else
                Stores.containers_shared.set {
                    runtime_message = i18n.tr("erro: ") .. tostring(problem),
                }
            end
        end,
    },
}
