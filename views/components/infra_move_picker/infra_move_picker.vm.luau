--!strict
-- infra_move_picker.vm.luau — escolher um serviço existente para mover para a
-- Infra: mostra o plano (o que muda, o que fica, o que bloqueia) antes de
-- confirmar na tela Infra.

local Stores = require("../../scripts/infra/screen_stores")
local State = require("../../scripts/infra/state")
return {
    store = Stores.infra_move_picker,
    state = { choice = "" },
    reset_on = { "session" },
    commands = {
        pick = function(vm: ComponentsInfraMovePickerVm, service_id: string?)
            vm.choice = tostring(service_id or "")
            local api = require("../../scripts/infra/state").api
            if not api or vm.choice == "" then
                return
            end
            local plan, problem =
                require("../../scripts/domain/infra_store").plan(
                    api,
                    vm.choice
                )
            if not plan then
                toast {
                    message = problem or i18n.tr("resposta inesperada"),
                    kind = "error",
                }
                return
            end
            State.session.infra_plan_service = vm.choice
            Stores.infra.set {
                infra_plan_changes = table.concat(plan.changes, "\n"),
                infra_plan_unchanged = table.concat(plan.unchanged, "\n"),
                infra_plan_blockers = table.concat(plan.blockers, "\n"),
                infra_plan_open = true,
            }
        end,
    },
}
