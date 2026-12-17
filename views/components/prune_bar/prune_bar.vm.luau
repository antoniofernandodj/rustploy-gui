--!strict
-- prune_bar.vm.luau — a barra "Limpar sem uso" das abas Imagens e Volumes (só
-- os dangling/anônimos, ou todos os sem uso). O resultado aparece em
-- `Stores.containers_shared.runtime_message`.

local format = require("../../scripts/presentation/format")
local Stores = require("../../scripts/infra/screen_stores")
return {
    state = { all_unused = false },
    commands = {
        clean = function(vm: ComponentsPruneBarVm)
            local is_images = vm.props.kind == "images"
            local all = vm.all_unused == true
            if
                not confirm {
                    title = if is_images
                        then i18n.tr("Limpar imagens sem uso?")
                        else i18n.tr("Limpar volumes sem uso?"),
                    message = if is_images
                        then i18n.tr(
                            "As imagens sem uso serão removidas agora. Essa "
                                .. "limpeza não pode ser desfeita."
                        )
                        else i18n.tr(
                            "Os volumes sem uso serão removidos agora. Essa "
                                .. "limpeza não pode ser desfeita."
                        ),
                    confirm_label = i18n.tr("Limpar"),
                    destructive = true,
                }
            then
                return
            end
            local api = require("../../scripts/infra/state").api
            if not api then
                return
            end
            local runtime_api = require("../../scripts/domain/runtime_api")
            if is_images then
                Stores.containers_shared.set(
                    "runtime_message",
                    if all
                        then i18n.tr("removendo TODAS as imagens sem uso…")
                        else i18n.tr("removendo imagens dangling…")
                )
            else
                Stores.containers_shared.set {
                    runtime_message = i18n.tr("removendo volumes sem uso…"),
                }
            end
            local response, problem
            if is_images then
                response, problem = runtime_api.prune_images(api, all)
            else
                response, problem = runtime_api.prune_volumes(api, all)
            end
            if response and response.PruneResult then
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
    },
}
