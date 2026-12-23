--!strict
-- images.vm.luau — Runtime > Imagens: remover uma imagem (a limpeza em lote é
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

-- O cache de build inteiro que nenhum build em andamento usa: imagens e
-- containers ficam.
local function clean_build_cache(): ()
    if
        not confirmed(
            i18n.tr("Limpar o cache de build?"),
            i18n.tr(
                "O próximo build de cada serviço e job começa do zero e "
                    .. "demora mais. Imagens, containers e volumes não são "
                    .. "tocados."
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
        runtime_message = i18n.tr("limpando o cache de build…"),
    }
    local response, problem = runtime_api().prune_build_cache(client)
    if response and response.PruneResult then
        Stores.containers_shared.set {
            runtime_message = i18n.tr("cache de build limpo: ") .. require(
                "../../../scripts/presentation/format"
            ).format_bytes(response.PruneResult.reclaimed_bytes) .. i18n.tr(
                " liberados"
            ),
        }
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
    return format.runtime_images(
        snap.runtime_images,
        State.search_term,
        Filters.on("runtime_images_only_used")
    )
end

return {
    store = Stores.of(
        Stores.containers_shared,
        Stores.executando_shared,
        Stores.images_shared,
        Stores.table_sort
    ),
    state = { runtime_images = "[]" },
    reset_on = { "rev" },
    init = function(vm: HomeRuntimeImagesVm)
        vm.runtime_images = rows()
    end,
    commands = {
        clean_build_cache = function(_vm: HomeRuntimeImagesVm)
            clean_build_cache()
        end,
        runtime_remove_image = function(
            _vm: HomeRuntimeImagesVm,
            image_id: string
        )
            if
                not confirmed(
                    i18n.tr("Remover imagem?"),
                    i18n.tr(
                        "A imagem será removida (docker rmi). Falha se algum "
                            .. "container a referencia."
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
                runtime_message = i18n.tr("removendo imagem…"),
            }
            removed(runtime_api().remove_image(client, image_id))
        end,
    },
}
