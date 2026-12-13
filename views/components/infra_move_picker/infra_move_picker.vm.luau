--!strict
-- infra_move_picker.vm.luau — escolher um serviço existente para mover para a
-- Infra: mostra o plano (o que muda, o que fica, o que bloqueia) antes de
-- confirmar na tela Infra.

local Screens = require("../../scripts/infra/screen_stores")
local State = require("../../scripts/infra/state")
return {
    store = Screens.infra_move_picker,
    state = { choice = "" },
    reset_on = { "session" },
    commands = {
        pick = function(vm, service_id: any)
            vm.choice = tostring(service_id or "")
            local api = require("../../scripts/infra/state").api
            if not api or vm.choice == "" then
                return
            end
            local ok, response =
                require("../../scripts/domain/infra_store").plan(
                    api,
                    vm.choice
                )
            if not ok or not response.InfraAdoptPlan then
                toast { message = tostring(response), kind = "error" }
                return
            end
            local plan = response.InfraAdoptPlan
            State.session.infra_plan_service = vm.choice
            Screens.infra.infra_plan_changes = table.concat(plan.changes, "\n")
            Screens.infra.infra_plan_unchanged =
                table.concat(plan.unchanged, "\n")
            Screens.infra.infra_plan_blockers =
                table.concat(plan.blockers, "\n")
            Screens.infra.infra_plan_open = true
        end,
    },
}
