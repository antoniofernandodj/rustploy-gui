--!strict
-- reorder_body.vm.luau — a janela "Reordenar serviços": o usuário arrasta as
-- linhas e "Reordenar" grava a ordem no daemon (ProjectServicesReorder →
-- `service_order` do project.yml); "Cancelar" só fecha. A janela é um motor
-- próprio, aberto por open_window com o projeto e a lista atual (`items` =
-- JSON [{id, name}]).

local Stores = require("../../scripts/infra/screen_stores")
local Api = require("../../scripts/infra/net/api")
local Helpers = require("../../scripts/support/helpers")

local function client(): Api.Client?
    local url = Stores.api.api_url or ""
    if url == "" then
        return nil
    end
    return Api.new(url, Stores.credential.api_token)
end

-- A lista exibida, numerada pela posição.
-- Um serviço da lista; `index` é a posição exibida.
type Item = { id: string, name: string, index: string? }

local function numbered(items: { Item }): { Item }
    local rows: { Item } = json.array {}
    for position, item in ipairs(items) do
        table.insert(
            rows,
            { id = item.id, name = item.name, index = tostring(position) }
        )
    end
    return rows
end

local function current(vm: ServicesReorderWindowReorderBodyVm): { Item }
    local _, rows = Helpers.decode_list(vm.reorder_rows)
    return rows or {}
end

return {
    store = Stores.services_reorder_window,
    state = { reorder_rows = json.array({}), reorder_error = "" },
    init = function(vm: ServicesReorderWindowReorderBodyVm)
        local ok, items =
            Helpers.decode_list(Stores.services_reorder_window.reorder_items)
        vm.reorder_rows = numbered((ok and items) or {})
    end,
    commands = {
        -- Arraste: um JSON array de ids na nova ordem (o `key` do laço é
        -- `id`).
        services_reorder_drag = function(
            vm: ServicesReorderWindowReorderBodyVm,
            reorder_json: string?
        )
            local decode_ok, ids = pcall(json.decode, reorder_json or "")
            if not decode_ok or type(ids) ~= "table" then
                return
            end
            local items = current(vm)
            local by_id: { [string]: Item } = {}
            for _, item in ipairs(items) do
                by_id[item.id] = item
            end
            local reordered = {}
            for _, id in ipairs(ids) do
                if by_id[id] then
                    table.insert(reordered, by_id[id])
                    by_id[id] = nil
                end
            end
            -- Rede de segurança: o que o arraste não citou segue no fim.
            for _, item in ipairs(items) do
                if by_id[item.id] then
                    table.insert(reordered, item)
                end
            end
            vm.reorder_rows = numbered(reordered)
        end,
        services_reorder_apply = function(
            vm: ServicesReorderWindowReorderBodyVm
        )
            local api = client()
            if not api then
                vm.reorder_error =
                    i18n.tr("sem conexão — reabra a janela pelo app")
                return
            end
            local ids = json.array {}
            for _, item in ipairs(current(vm)) do
                table.insert(ids, item.id)
            end
            local project_id =
                Stores.services_reorder_window.reorder_project_id
            local reorder_ok, reorder_response = api:rpc_checked {
                ProjectServicesReorder = {
                    project_id = project_id,
                    service_ids = ids,
                },
            }
            if not reorder_ok then
                vm.reorder_error = "erro: " .. tostring(reorder_response)
                return
            end
            broadcast("services_reordered", { project_id = project_id })
            close_window()
        end,
        cancel = function(_vm: ServicesReorderWindowReorderBodyVm)
            close_window()
        end,
    },
}
