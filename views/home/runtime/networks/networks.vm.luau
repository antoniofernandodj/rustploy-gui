--!strict
-- networks.vm.luau — Runtime > Networks: limpar as redes sem uso e remover uma
-- rede.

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

local State = require("../../../scripts/infra/state")
local format = require("../../../scripts/presentation/format")
local Filters = require("../../../scripts/support/filters")

-- A lista vem do snapshot: o `rev` (a revisão dele) reinicia o estado e o
-- `init` a refaz.
local function rows(): string
    local snap = State.snap
    if not snap then
        return "[]"
    end
    return format.runtime_networks(
        snap.runtime_networks,
        State.search_term,
        Filters.on("runtime_networks_only_used")
    )
end

return {
    store = Stores.of(
        Stores.containers_shared,
        Stores.executando_shared,
        Stores.networks_shared,
        Stores.table_sort
    ),
    state = { runtime_networks = "[]" },
    reset_on = { "rev" },
    init = function(vm: HomeRuntimeNetworksVm)
        vm.runtime_networks = rows()
    end,
    commands = {
        runtime_prune_networks = function(_vm: HomeRuntimeNetworksVm)
            if
                not confirmed(
                    i18n.tr("Limpar redes sem uso?"),
                    i18n.tr(
                        "As redes sem uso serão removidas agora. Essa limpeza "
                            .. "não pode ser desfeita."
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
                runtime_message = i18n.tr("removendo redes sem uso…"),
            }
            local response, problem = runtime_api().prune_networks(client)
            if response and response.PruneResult then
                local format = require("../../../scripts/presentation/format")
                Stores.containers_shared.set {
                    runtime_message = string.format(
                        i18n.tr("removidos: %d · %s liberados"),
                        response.PruneResult.count or 0,
                        format.format_bytes(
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
        end,
        runtime_remove_network = function(
            _vm: HomeRuntimeNetworksVm,
            network_id: string
        )
            if
                not confirmed(
                    i18n.tr("Remover rede?"),
                    i18n.tr(
                        "A rede será removida (docker network rm). Falha se "
                            .. "houver container anexado."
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
                runtime_message = i18n.tr("removendo rede…"),
            }
            removed(runtime_api().remove_network(client, network_id))
        end,
    },
}
