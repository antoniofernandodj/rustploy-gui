--!strict
-- volumes.vm.luau — Runtime > Volumes: remover um volume (a limpeza em lote é
-- do prune_bar).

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
    return format.runtime_volumes(
        snap.runtime_volumes,
        State.search_term,
        Filters.on("runtime_volumes_only_used"),
        Filters.on("runtime_volumes_only_orphan")
    )
end

return {
    store = Stores.of(
        Stores.containers_shared,
        Stores.executando_shared,
        Stores.runtime_shared,
        Stores.table_sort
    ),
    state = { runtime_volumes = "[]" },
    reset_on = { "rev" },
    init = function(vm: HomeRuntimeVolumesVm)
        vm.runtime_volumes = rows()
    end,
    commands = {
        runtime_remove_volume = function(
            _vm: HomeRuntimeVolumesVm,
            name: string
        )
            if
                not confirmed(
                    i18n.tr("Remover volume?"),
                    i18n.tr(
                        "O volume será removido (docker volume rm). Falha se "
                            .. "estiver em uso. Ação irreversível."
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
                runtime_message = i18n.tr("removendo volume…"),
            }
            removed(runtime_api().remove_volume(client, name))
        end,
    },
}
