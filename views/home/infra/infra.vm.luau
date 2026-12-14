--!strict
-- infra.vm.luau — a tela Infra: recarregar, abrir o assistente e o painel de
-- "mover para a Infra" (plano → confirmar). A lista e a conversa com o daemon
-- estão em domain/infra_store.

local Stores = require("../../scripts/infra/screen_stores")
local State = require("../../scripts/infra/state")
local H = {}

local function store(): any
    return require("../../scripts/domain/infra_store")
end

local Mod = require("../../scripts/handlers/services/wizard")

-- "+ Novo item" da tela Infra: o mesmo wizard, só com banco, broker e
-- armazenamento, terminando em InfraCreate + deploy.
function H.open_infra_wizard_window(): ()
    Mod.open_wizard("", "", true)
end

return {
    store = Stores.infra,
    state = {},
    commands = {
        open_infra_wizard_window = function(_vm)
            H.open_infra_wizard_window()
        end,
        infra_refresh = function(_vm)
            require("../../scripts/presentation/infra_view").load()
        end,
        infra_plan_cancel = function(_vm)
            Stores.infra.set { infra_plan_open = false }
        end,
        infra_adopt = function(_vm)
            local api = require("../../scripts/infra/state").api
            if not api then
                return
            end
            local ok, response =
                store().adopt(api, State.session.infra_plan_service)
            if not ok then
                toast { message = tostring(response), kind = "error" }
                return
            end
            Stores.infra.set { infra_plan_open = false }
            toast {
                message = i18n.tr("item movido para a Infra"),
                kind = "success",
            }
            require("../../scripts/presentation/infra_view").load()
        end,
    },
}
