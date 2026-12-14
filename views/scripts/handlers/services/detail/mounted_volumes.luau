--!strict
--!nolint FunctionUnused
-- handlers/services/detail/mounted_volumes.luau — volumes montados (aba
-- Dados). Parte de handlers/services/services.luau (a fachada); as funções
-- ficam em `M` (detail/hub.luau), a tabela única que os consumidores e os
-- testes enxergam.

local Protocol = require("../../../types/protocol")
local Stores = require("../../../infra/screen_stores")
local State = require("../../../infra/state")
local M = require("hub")

-- As montagens do spec e as opções do "volume existente" (os órfãos e os sem
-- dono da lista de volumes do snapshot). Só serviço Application: um Compose
-- declara os volumes no próprio arquivo.
local service_volume_mounts: { any } = {}

function M.publish_volumes(service_record: any): ()
    local spec = service_record.spec
    local supported = spec.source.Compose == nil
    Stores.dados.set("service_volumes_supported", supported)
    service_volume_mounts = spec.volumes or {}
    local rows = {}
    for index, mount in ipairs(service_volume_mounts) do
        table.insert(rows, {
            index = tostring(index),
            source = mount.host_path,
            target = mount.container_path,
            mode = mount.read_only and i18n.tr("só leitura") or "",
        })
    end
    Stores.dados.set {
        service_volume_rows = json.array(rows),
        service_volume_count = #rows,
    }
    local options = {}
    local snap = State.snap
    local volumes: { Protocol.RuntimeVolumeInfo } = (
        snap and snap.runtime_volumes
    ) or {}
    for _, volume in ipairs(volumes) do
        -- Sem dono, e não anônimo (nome de 64 hex: o motor criou para um
        -- VOLUME da imagem; não há o que adotar).
        local anonymous = #volume.name == 64
            and volume.name:match("^%x+$") ~= nil
        if volume.service == nil and not anonymous then
            local label = volume.name
            if volume.orphan_of then
                label = label
                    .. " — "
                    .. string.format(i18n.tr("órfão: %s"), volume.orphan_of)
            end
            table.insert(options, {
                name = volume.name,
                label = label,
                orphan = volume.orphan_of ~= nil,
            })
        end
    end
    table.sort(options, function(left: any, right: any)
        if left.orphan ~= right.orphan then
            return left.orphan
        end
        return left.name < right.name
    end)
    Stores.volume_attach.set { service_volume_options = json.array(options) }
end

function M.service_volume_detach(index_text: string): ()
    local mount = service_volume_mounts[tonumber(index_text) or 0]
    local api = State.api
    if not mount or not api then
        return
    end
    local confirmed = confirm {
        title = string.format(
            i18n.tr("Desmontar %s de %s?"),
            mount.host_path,
            mount.container_path
        ),
        message = i18n.tr(
            "O serviço deixa de ver esses dados no próximo deploy. Os dados "
                .. "ficam no servidor."
        ),
        confirm_label = i18n.tr("Desmontar"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    local detach_ok, detach_response = api:rpc_checked {
        ServiceVolumeDetach = {
            service_id = Stores.selection_service.selected_service,
            container_path = mount.container_path,
        },
    }
    if detach_ok then
        toast {
            message = i18n.tr("desmontado: vale no próximo deploy"),
            kind = "success",
        }
    else
        toast { message = tostring(detach_response), kind = "error" }
    end
    M.fetch_service_detail(Stores.selection_service.selected_service)
end

return M
