--!strict
--!nolint FunctionUnused
-- handlers/services/detail/deployments.luau — deployments (build log + delete).
-- Parte de handlers/services/services.luau (a fachada); as funções ficam em `M`
-- (detail/hub.luau), a tabela única que os consumidores e os testes enxergam.

local State = require("../../../infra/state")
local M = require("hub")

-- Abre os build logs de um deployment numa JANELA à parte (mesma janela
-- genérica dos runtime logs — ver open_logs_window). Busca o histórico na hora
-- via GetBuildLogs (ação despachada → fetch funciona) e semeia; a janela então
-- segue ao vivo pelo endpoint dedicado /api/deployments/<id>/build-logs. Isola
-- o custo de rolar milhares de linhas de build fora da árvore da janela
-- principal.
function M.deployment_logs(deployment_id: string): ()
    if not deployment_id or deployment_id == "" then
        return
    end
    local seed = json.array({})
    local api = State.api
    if api then
        local get_build_logs_ok, get_build_logs_response =
            api:rpc { GetBuildLogs = { deployment_id = deployment_id } }
        if get_build_logs_ok and get_build_logs_response.BuildLogs then
            seed = json.array(get_build_logs_response.BuildLogs)
        end
    end
    open_window {
        component = "log",
        size = "900 560",
        decorations = false,
        title = i18n.tr("Build — ") .. string.sub(deployment_id, 1, 12),
        resizable = true,
        data = {
            api_url = ctx.api_url or "",
            api_token = ctx.api_token or "",
            log_window_title = i18n.tr("Build logs · ")
                .. string.sub(deployment_id, 1, 12),
            log_window_stream_url = "/api/deployments/"
                .. deployment_id
                .. "/build-logs",
            log_window_seed = seed,
        },
    }
end

function M.delete_deployment(deployment_id: string): ()
    local confirmed = confirm {
        title = i18n.tr("Remover deployment?"),
        message = i18n.tr(
            "O registro do deployment e seus build logs serão removidos. Essa "
                .. "ação não pode ser desfeita."
        ),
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
    local deploy_delete_ok, deploy_delete_response =
        api:rpc_checked { DeployDelete = { deployment_id = deployment_id } }
    ctx.service_action_message = deploy_delete_ok
            and i18n.tr("deployment removido")
        or ("erro: " .. deploy_delete_response)
    if not deploy_delete_ok then
        toast { message = tostring(deploy_delete_response), kind = "error" }
    end
    M.fetch_service_detail(ctx.selected_service)
end

return M
