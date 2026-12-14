--!strict
-- executando.vm.luau — deploys em execução: cancelar e abrir/fechar o painel
-- de detalhe de um serviço.

local Stores = require("../../../scripts/infra/screen_stores")
local State = require("../../../scripts/infra/state")
local function stream(): any
    return require("../../../scripts/handlers/shell/stream")
end

return {
    store = {
        Stores.executando,
        Stores.executando_shared,
        Stores.deploy_engine_shared_3,
    },
    state = {},
    commands = {
        queue_cancel = function(_vm, deployment_id: any)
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
            local api = require("../../../scripts/infra/state").api
            if not api or not deployment_id or deployment_id == "" then
                return
            end
            local ok, response = require(
                "../../../scripts/domain/deploy_queue_api"
            ).cancel(api, deployment_id)
            if ok then
                toast {
                    message = i18n.tr("Deploy cancelado"),
                    kind = "success",
                }
            else
                toast { message = tostring(response), kind = "error" }
            end
            stream().refresh_now()
        end,
        deploy_engine_open_detail = function(_vm, service_id: any)
            local snap = require("../../../scripts/infra/state").snap
            State.session.deploy_engine_detail_id = service_id
            Stores.executando.set { deploy_engine_detail_open = true }
            stream().refresh_deploy_engine_detail(
                snap and snap.engine and snap.engine.active
            )
        end,
        deploy_engine_close_detail = function(_vm)
            State.session.deploy_engine_detail_id = ""
            Stores.executando.set { deploy_engine_detail_open = false }
        end,
    },
}
