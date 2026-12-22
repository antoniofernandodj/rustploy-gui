--!strict
-- handlers/shell/explorer_detail.luau — o serviço ou o job aberto dentro do
-- painel do Explorador: carrega o detalhe quando a aba chega nele e mantém o
-- cabeçalho em dia a cada snapshot.

local SnapshotTypes = require("../../types/snapshot")
local Stores = require("../../infra/screen_stores")
local State = require("../../infra/state")
local Tree = require("../../presentation/explorer_tree")
local Overview = require("../../presentation/service_overview")
local Tabs = require("explorer_tabs")

local M = {}

-- O que está carregado nos stores do detalhe (`aba:tipo:id`): eles são um só
-- por janela, então trocar de aba do Explorador recarrega.
local loaded = ""

--- O painel que um nó pede: folder | service | job | remote_service.
function M.content_of(node: Tree.Node?): string
    if not node then
        return "folder"
    elseif node.kind == "remote_service" then
        return "remote_service"
    elseif
        node.kind == "service"
        or node.kind == "infra_item"
        or node.kind == "infra_link"
    then
        return "service"
    end
    return if node.kind == "job" then "job" else "folder"
end

local function publish_overview(node: Tree.Node): ()
    local snap = State.snap
    for _, entry in ipairs(snap and snap.services or {}) do
        local record: SnapshotTypes.SnapshotServiceRecord = entry.service
        local service_id: string = record.id
        if service_id == node.ref then
            Stores.service_overview.set(Overview.build {
                record = record,
                project_name = entry.project_name,
                metrics = State.metrics_by_id[node.ref],
                deployments = snap and snap.deployments,
                repo_ref = State.repo_refs_by_id[node.ref],
            })
            break
        end
    end
    Stores.service_overview.set {
        overview_icon = Tree.icon(node),
        overview_tone = Tree.tone(node),
    }
end

--- A aba interna (Geral, Ambiente…) que a pessoa deixou aberta.
function M.remember_tab(node: Tree.Node?): ()
    local content = M.content_of(node)
    if content == "service" then
        Tabs.current().detail_tab = Stores.navigation.tab or ""
    elseif content == "job" then
        Tabs.current().detail_tab = Stores.job.job_tab or ""
    end
end

--- Acerta o painel com o nó em que a aba está.
function M.sync(node: Tree.Node?): ()
    local content = M.content_of(node)
    Stores.explorer.set { explorer_content = content }
    if not node or content == "folder" then
        if loaded ~= "" then
            loaded = ""
            Stores.selection_service.set { selected_service = "" }
            Stores.selection_job.set { selected_job = "" }
        end
        return
    end
    if content == "service" then
        publish_overview(node)
    elseif content == "remote_service" then
        -- O serviço de outro servidor: só o que o ServiceList trouxe.
        require("../network/remote_service").show_service(
            node.server_ref,
            node.ref
        )
        return
    end
    local tab = Tabs.current()
    local key = tab.id .. ":" .. content .. ":" .. node.ref
    if loaded == key or not State.api then
        return
    end
    loaded = key
    if content == "service" then
        require("../services/detail/detail").load_service(
            node.ref,
            if tab.detail_tab ~= "" then tab.detail_tab else "overview"
        )
    else
        require("../jobs/job_screen").load(
            node.ref,
            if tab.detail_tab ~= "" then tab.detail_tab else "general"
        )
    end
end

--- Recarrega o que está aberto (Exibir → Atualizar).
function M.forget(): ()
    loaded = ""
end

return M
