--!strict
-- volume_attach.vm.luau — o formulário "montar volume" da aba Data: o volume
-- existente (ou um nome novo), o caminho no container e só-leitura. O que fala
-- com a API mora em domain/service_volume.luau.

local Stores = require("../../scripts/infra/screen_stores")
local ServiceVolume = require("../../scripts/domain/service_volume")

return {
    store = Stores.volume_attach,
    state = {
        existing = "",
        name = "",
        target = "",
        read_only = false,
    },
    reset_on = { "service_id" },

    commands = {
        attach = function(vm: ServiceVolumeAttachVm)
            local api = require("../../scripts/infra/state").api
            if not api then
                return
            end
            local source, target, problem = ServiceVolume.source_and_target(
                vm.existing,
                vm.name,
                vm.target
            )
            if source == nil or target == nil then
                toast { message = problem or "", kind = "error" }
                return
            end
            local failure = ServiceVolume.attach(
                api,
                vm.props.service_id,
                source,
                target,
                vm.read_only
            )
            if failure ~= nil then
                toast { message = failure, kind = "error" }
            else
                toast {
                    message = string.format(
                        i18n.tr("%s montado em %s: vale no próximo deploy"),
                        source,
                        target
                    ),
                    kind = "success",
                }
                vm:reset("existing", "name", "target", "read_only")
            end
            local Services =
                require("../../scripts/handlers/services/services")
            Services.fetch_service_detail(vm.props.service_id)
        end,
    },
}
