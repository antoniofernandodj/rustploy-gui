--!strict
-- retention_form.vm.luau — política de retenção de tags do registry
-- (ligar/desligar e quantas manter). Roda antes de cada GC no daemon; nunca
-- apaga a tag que um serviço usa.

return {
    state = {
        enabled = false,
        keep_last = "10",
    },
    reset_on = { "saved_enabled", "saved_keep_last" },

    init = function(vm: HomeRuntimeRetentionFormVm)
        vm.enabled = vm.props.saved_enabled == true
        local saved = tostring(vm.props.saved_keep_last or "")
        vm.keep_last = if saved == "" then "10" else saved
    end,

    commands = {
        save = function(vm: HomeRuntimeRetentionFormVm)
            local api = require("../../../scripts/infra/state").api
            if not api then
                return
            end
            local keep_last = math.floor(
                tonumber(
                    require("../../../scripts/support/helpers").trim(
                        tostring(vm.keep_last)
                    )
                ) or 0
            )
            if keep_last < 1 then
                toast {
                    message = i18n.tr(
                        "informe quantas tags manter (mínimo 1)"
                    ),
                    kind = "error",
                }
                return
            end
            local response, problem = require(
                "../../../scripts/domain/registry_api"
            ).retention_set(api, vm.enabled :: boolean, keep_last)
            if response then
                toast { message = i18n.tr("retenção salva"), kind = "success" }
                require("../../../scripts/handlers/shell/stream").refresh_now()
            else
                toast {
                    message = i18n.tr("erro: ") .. tostring(problem),
                    kind = "error",
                }
            end
        end,
    },
}
