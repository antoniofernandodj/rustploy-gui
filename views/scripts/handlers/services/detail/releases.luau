--!strict
--!nolint FunctionUnused
-- handlers/services/detail/releases.luau — comparar e voltar release. Parte de
-- handlers/services/services.luau (a fachada); as funções ficam em `M`
-- (detail/hub.luau), a tabela única que os consumidores e os testes enxergam.

local Stores = require("../../../infra/screen_stores")
local Common = require("common")
local State = require("../../../infra/state")
local format = require("../../../presentation/format")
local service_releases_by_id = Common.service_releases_by_id
local M = require("hub")

-- "Comparar": o que um "voltar para esta" mudaria (do declarado agora para a
-- release), num painel na própria aba Deployments.
function M.release_compare(release_id: string): ()
    local api = State.api
    if not api or not release_id or release_id == "" then
        return
    end
    local release_diff_ok, release_diff_response =
        api:rpc_checked { ReleaseDiff = { release_id = release_id } }
    if not release_diff_ok or not release_diff_response.ReleaseDiff then
        toast { message = tostring(release_diff_response), kind = "error" }
        return
    end
    local release = service_releases_by_id[release_id]
    local number = release and tostring(release.number) or "?"
    local changes = release_diff_response.ReleaseDiff.changes or {}
    Stores.deployments.set { release_diff_open = true }
    Stores.deployments.set("release_diff_release_id", release_id)
    Stores.deployments.set {
        release_diff_title = string.format(i18n.tr("Atual → v%s"), number),
    }
    Stores.deployments.set(
        "release_diff_groups",
        format.release_diff_groups(changes)
    )
    Stores.deployments.set { release_diff_is_empty = #changes == 0 }
    Stores.deployments.set(
        "release_diff_can_rollback",
        release ~= nil
            and release.is_current ~= true
            and release.image_status ~= "Missing"
    )
end

function M.release_diff_close(): ()
    Stores.deployments.set {
        release_diff_open = false,
        release_diff_release_id = "",
    }
end

-- "Voltar para esta": sobrescreve a configuração do serviço com a da release
-- e faz o deploy com a imagem dela, sem build.
function M.release_rollback(release_id: string): ()
    local release = service_releases_by_id[release_id]
    if not release then
        return
    end
    local confirmed = confirm {
        title = string.format(i18n.tr("Voltar para a v%d?"), release.number),
        message = i18n.tr(
            "A configuração do serviço será substituída pela desta release e "
                .. "o "
                .. "deploy usará a imagem dela, sem build. As variáveis do "
                .. "projeto "
                .. "não voltam, e os secrets valem com o valor atual."
        ),
        confirm_label = i18n.tr("Voltar para esta"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    local api = State.api
    if not api then
        return
    end
    local release_rollback_ok, release_rollback_response =
        api:rpc_checked { ReleaseRollback = { release_id = release_id } }
    if release_rollback_ok then
        toast {
            message = string.format(
                i18n.tr("voltando para a v%d"),
                release.number
            ),
            kind = "success",
        }
        M.release_diff_close()
    else
        toast { message = tostring(release_rollback_response), kind = "error" }
    end
    M.fetch_service_detail(Stores.selection_service.selected_service)
end

return M
