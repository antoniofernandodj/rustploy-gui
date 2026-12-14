--!strict
-- domain/service_volume.luau — montar um volume num serviço: valida o que se
-- digitou e fala com a API. Não toca em store nem abre toast.

local Api = require("../infra/net/api")
local Helpers = require("../support/helpers")

local M = {}

-- A origem (o nome digitado vence o volume escolhido) e o destino no
-- container, ou o motivo de não servir.
function M.source_and_target(
    existing: string,
    name: string,
    target: string
): (string?, string?, string?)
    local source = Helpers.trim(name)
    if source == "" then
        source = Helpers.trim(existing)
    end
    local container_path = Helpers.trim(target)
    if source == "" or container_path == "" then
        return nil,
            nil,
            i18n.tr(
                "Escolha um volume (ou digite um nome) e o caminho no "
                    .. "container."
            )
    end
    return source, container_path, nil
end

-- Devolve o erro (ou nil se montou).
function M.attach(
    api: Api.Client,
    service_id: string,
    source: string,
    target: string,
    read_only: boolean
): string?
    local ok, response = api:rpc_checked {
        ServiceVolumeAttach = {
            service_id = service_id,
            volume = {
                host_path = source,
                container_path = target,
                read_only = read_only,
            },
        },
    }
    if ok then
        return nil
    end
    return tostring(response)
end

return M
