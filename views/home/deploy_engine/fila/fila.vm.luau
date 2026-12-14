--!strict
-- fila.vm.luau — a fila global de deploys (um por vez): cancelar, furar fila,
-- reordenar por arraste e pausar/retomar. A conversa com o daemon está em
-- domain/deploy_queue_api; o refresh vem do snapshot (refresh_now).

local Protocol = require("../../../scripts/types/protocol")
local Stores = require("../../../scripts/infra/screen_stores")
local function api_and_refresh()
    return require("../../../scripts/infra/state").api,
        require("../../../scripts/handlers/shell/stream")
end

local function report(
    response: Protocol.ResponseFields?,
    problem: string?,
    success_message: string?
)
    if response then
        if success_message then
            toast { message = success_message, kind = "success" }
        end
    else
        toast { message = tostring(problem), kind = "error" }
    end
end

return {
    store = Stores.of(Stores.deploy_engine_shared, Stores.fila),
    state = {},
    commands = {
        queue_cancel = function(
            _vm: HomeDeployEngineFilaVm,
            deployment_id: string
        )
            if
                not confirm {
                    title = i18n.tr("Cancelar este deploy?"),
                    message = i18n.tr(
                        "O deploy sai da fila, ou é interrompido se já "
                            .. "começou. A versão que está no ar continua."
                    ),
                    confirm_label = i18n.tr("Cancelar deploy"),
                    destructive = true,
                }
            then
                return
            end
            local api, stream = api_and_refresh()
            if not api or not deployment_id or deployment_id == "" then
                return
            end
            local response, problem = require(
                "../../../scripts/domain/deploy_queue_api"
            ).cancel(api, deployment_id)
            report(response, problem, i18n.tr("Deploy cancelado"))
            stream.refresh_now()
        end,
        queue_promote = function(
            _vm: HomeDeployEngineFilaVm,
            deployment_id: string
        )
            local api, stream = api_and_refresh()
            if not api or not deployment_id or deployment_id == "" then
                return
            end
            local response, problem = require(
                "../../../scripts/domain/deploy_queue_api"
            ).promote(api, deployment_id)
            report(response, problem, nil)
            stream.refresh_now()
        end,
        -- `order_json`: array JSON de deployment_ids na nova ordem (o
        -- reorder_key do foreach).
        queue_reorder = function(
            _vm: HomeDeployEngineFilaVm,
            order_json: string
        )
            local api, stream = api_and_refresh()
            if not api or not order_json then
                return
            end
            local decoded, order = pcall(json.decode, order_json)
            if not decoded or type(order) ~= "table" then
                return
            end
            local response, problem = require(
                "../../../scripts/domain/deploy_queue_api"
            ).reorder(api, order)
            report(response, problem, nil)
            stream.refresh_now()
        end,
        -- `Stores.fila.deploy_engine_paused` reflete o snapshot; aqui só se
        -- inverte.
        queue_toggle_pause = function(_vm: HomeDeployEngineFilaVm)
            local api, stream = api_and_refresh()
            if not api then
                return
            end
            local paused =
                not require("../../../scripts/support/helpers").is_true(
                    Stores.fila.deploy_engine_paused
                )
            local response, problem = require(
                "../../../scripts/domain/deploy_queue_api"
            ).set_paused(api, paused)
            report(
                response,
                problem,
                paused and i18n.tr("Fila pausada") or i18n.tr("Fila retomada")
            )
            stream.refresh_now()
        end,
    },
}
