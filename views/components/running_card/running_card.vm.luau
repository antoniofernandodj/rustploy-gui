--!strict
-- running_card.vm.luau — os botões da tela; a lógica está nos handlers.

local H = {}

local function projects()
    return require("../../scripts/handlers/projects/projects")
end

local function detail()
    return require("../../scripts/handlers/services/detail/detail")
end

local State = require("../../scripts/infra/state")
local Stream = require("../../scripts/handlers/shell/stream")

-- Painel "Em execução": copia a URL COMPLETA do webhook (o card mostra o token
-- mascarado até o usuário pedir).
function H.copy_webhook(url: string): ()
    copy(url)
    toast { message = i18n.tr("Webhook copiado"), kind = "success" }
end

-- Alterna entre token mascarado e visível no card; reconstrói a lista na hora
-- (sem rede) a partir do último snapshot.
function H.running_toggle_reveal(service_id: string): ()
    State.running_revealed[service_id] = not State.running_revealed[service_id]
    Stream.rebuild_lists()
end

local Mod = require("../../scripts/handlers/services/services")

-- Atalho "Deploy" do painel "Em execução": dispara o deploy sem abrir o
-- serviço.
function H.running_deploy(service_id: string): ()
    Mod.start_deploy(service_id)
end

return {
    state = {},
    commands = {
        open_service = function(_vm: ComponentsRunningCardVm, arg: string)
            detail().open_service(arg)
        end,
        running_deploy = function(_vm: ComponentsRunningCardVm, arg: string)
            H.running_deploy(arg)
        end,
        copy_webhook = function(_vm: ComponentsRunningCardVm, arg: string)
            H.copy_webhook(arg)
        end,
        running_toggle_reveal = function(
            _vm: ComponentsRunningCardVm,
            arg: string
        )
            H.running_toggle_reveal(arg)
        end,
        service_stop_id = function(_vm: ComponentsRunningCardVm, arg: string)
            projects().service_stop_id(arg)
        end,
    },
}
