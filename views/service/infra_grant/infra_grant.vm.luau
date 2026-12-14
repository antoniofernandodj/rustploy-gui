--!strict
-- infra_grant.vm.luau — dar a um projeto acesso ao item da Infra aberto
-- (instância inteira, ou um banco/bucket com nome).

local Stores = require("../../scripts/infra/screen_stores")
return {
    store = Stores.infra_grant,
    state = { project = "", name = "" },
    reset_on = { "service_id" },
    commands = {
        grant = function(vm: ServiceInfraGrantVm)
            local state = require("../../scripts/infra/state")
            local store = require("../../scripts/domain/infra_store")
            local item = store.item_by_id(
                tostring(Stores.selection_service.selected_service or "")
            )
            local name = (tostring(vm.name or "")):match("^%s*(.-)%s*$") or ""
            local project_id = tostring(vm.project or "")
            local whole = item ~= nil and item.resource_kind == "Instance"
            if
                not state.api
                or not item
                or project_id == ""
                or (not whole and name == "")
            then
                toast {
                    message = i18n.tr("Escolha o projeto e o nome."),
                    kind = "error",
                }
                return
            end
            local problem = store.grant(state.api, item, project_id, name)
            if problem == nil then
                toast {
                    message = i18n.tr(
                        "acesso criado; vale no próximo deploy do projeto"
                    ),
                    kind = "success",
                }
                require("../../scripts/presentation/infra_view").load()
                vm:reset("name")
            else
                toast { message = problem, kind = "error" }
            end
        end,
    },
}
