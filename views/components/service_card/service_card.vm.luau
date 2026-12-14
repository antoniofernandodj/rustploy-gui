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

local State = require("../../scripts/infra/state")
local Stream = require("../../scripts/handlers/shell/stream")
local History = require("../../scripts/handlers/shell/history")
local Volumes = require("../../scripts/handlers/services/volumes")

function H.stop_delete_service(service_id: string): ()
    -- Jobs gatilhados por este serviço são removidos em cascata
    -- pelo daemon — avisa quais no confirm (jobs_by_id vem do snapshot).
    local deployment_names = {}
    for _, job in State.jobs_by_id do
        if job.trigger_service_id == service_id then
            table.insert(deployment_names, tostring(job.name))
        end
    end
    local message = i18n.tr("O serviço será parado e removido.")
    if #deployment_names > 0 then
        table.sort(deployment_names)
        message = message
            .. i18n.tr(
                "Os jobs que dependem dele também serão "
                    .. "removidos, com histórico: "
            )
            .. table.concat(deployment_names, ", ")
            .. "."
    end
    message = message .. i18n.tr(" Essa ação não pode ser desfeita.")
    local confirmed = confirm {
        title = i18n.tr("Parar e remover serviço?"),
        message = message,
        confirm_label = i18n.tr("Remover"),
        destructive = true,
    }

    if not confirmed then
        return
    end

    local api = State.api
    if not api then
        return
    end
    Stores.project_services.set {
        project_action_message = i18n.tr("removendo…"),
    }
    local service_stop_ok, service_stop_response =
        api:rpc_checked { ServiceStop = { service_id = service_id } }
    if not service_stop_ok then
        Stores.project_services.set {
            project_action_message = i18n.tr("erro ao parar: ")
                .. service_stop_response,
        }
        toast { message = tostring(service_stop_response), kind = "error" }
        return
    end
    -- Segunda pergunta: os volumes (os dados) vão junto? Não = ficam no
    -- servidor e aparecem como órfãos em Runtime → Volumes.
    local delete_volumes = confirm {
        title = i18n.tr(
            "Apagar também os volumes deste serviço (os dados)?"
        ),
        message = i18n.tr(
            "Apagar = os dados são apagados, sem volta. Manter = os volumes "
                .. "ficam no servidor e aparecem como órfãos na tela Runtime "
                .. "→ "
                .. "Volumes."
        ),
        confirm_label = i18n.tr("Apagar os dados"),
        cancel_label = i18n.tr("Manter os volumes"),
        destructive = true,
    }
    -- Terceira pergunta, só se a stack usa volumes emprestados (externos):
    -- eles já existiam antes dela e nunca saem sem uma escolha própria.
    local delete_external = false
    local borrowed = Volumes.borrowed_by(service_id)
    if #borrowed > 0 then
        delete_external = confirm {
            title = i18n.tr("Apagar também os volumes emprestados?"),
            message = string.format(
                i18n.tr(
                    "Este serviço usa volumes que já existiam antes dele "
                        .. "(external): %s. "
                        .. "Apagar = esses dados somem também. Manter = eles "
                        .. "ficam no servidor."
                ),
                table.concat(borrowed, ", ")
            ),
            confirm_label = i18n.tr("Apagar os emprestados"),
            cancel_label = i18n.tr("Manter os emprestados"),
            destructive = true,
        }
    end
    local service_delete_ok, service_delete_response = api:rpc_checked {
        ServiceDelete = {
            id = service_id,
            delete_volumes = delete_volumes == true,
            delete_external_volumes = delete_external == true,
        },
    }
    Stores.project_services.set(
        "project_action_message",
        service_delete_ok and i18n.tr("serviço parado e removido")
            or (i18n.tr("erro ao remover: ") .. service_delete_response)
    )
    if service_delete_ok then
        History.drop("selected_service", service_id)
        toast {
            message = tostring(i18n.tr("Serviço removido")),
            kind = "success",
        }
    else
        toast { message = tostring(service_delete_response), kind = "error" }
    end
    Stream.refresh_now()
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
            H.stop_delete_service(arg)
        end,
    },
}
