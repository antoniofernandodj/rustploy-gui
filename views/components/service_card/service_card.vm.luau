--!strict
-- service_card.vm.luau — os botões da tela; a lógica está nos handlers.

local Stores = require("../../scripts/infra/screen_stores")
local H = {}

local function projects()
    return require("../../scripts/handlers/projects/projects")
end

local function bundle()
    return require("../../scripts/handlers/services/bundle")
end

local function detail()
    return require("../../scripts/handlers/services/detail/detail")
end

local Mod = require("../../scripts/handlers/services/services")

function H.copy_container_name(name: string): ()
    copy(name)
    toast { message = i18n.tr("Nome copiado"), kind = "success" }
end

function H.copy_container_id(container_id: string): ()
    copy(container_id)
    toast { message = i18n.tr("ID copiado"), kind = "success" }
end

-- Botão ▶ do cartão do serviço na lista do projeto: o mesmo deploy da tela do
-- serviço, sem abri-la.
function H.service_card_deploy(service_id: string): ()
    Mod.start_deploy(service_id)
end

return {
    state = {},
    commands = {
        open_export_window = function(
            _vm: ComponentsServiceCardVm,
            arg: string
        )
            bundle().open_export_window(arg)
        end,
        copy_container_name = function(
            _vm: ComponentsServiceCardVm,
            arg: string
        )
            H.copy_container_name(arg)
        end,
        copy_container_id = function(
            _vm: ComponentsServiceCardVm,
            arg: string
        )
            H.copy_container_id(arg)
        end,
        open_service = function(_vm: ComponentsServiceCardVm, arg: string)
            detail().open_service(arg)
        end,
        service_card_deploy = function(
            _vm: ComponentsServiceCardVm,
            arg: string
        )
            H.service_card_deploy(arg)
        end,
        service_stop_id = function(_vm: ComponentsServiceCardVm, arg: string)
            projects().service_stop_id(arg)
        end,
        stop_delete_service = function(
            _vm: ComponentsServiceCardVm,
            arg: string
        )
            projects().stop_delete_service(arg)
        end,
    },
}
