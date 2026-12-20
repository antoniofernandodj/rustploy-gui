--!strict
-- remote_links.vm.luau — o estado do formulário "Conectar serviço remoto";
-- a lógica está em handlers/network/remote_links.luau.

local RemoteNetwork = require("../../scripts/domain/remote_network")
local Presentation = require("../../scripts/presentation/remote_network")

local function remote_links()
    return require("../../scripts/handlers/network/remote_links")
end

local Protocol = require("../../scripts/types/protocol")

-- O spec chega como prop (JSON, do store `shell`).
local function links_of(vm: ServiceRemoteLinksVm): { Protocol.RemoteLink }
    local spec =
        require("../../scripts/domain/service_spec").from_prop(vm.props.spec)
    local links: { Protocol.RemoteLink } = spec.remote_links or {}
    return links
end

return {
    -- As listas são texto JSON: é o que o `select` lê, e uma tabela nova a
    -- cada passada não estabiliza.
    state = {
        server_options = "[]",
        server_id = "",
        project_options = "[]",
        project_id = "",
        service_options = "[]",
        remote_service_id = "",
        endpoint_options = "[]",
        endpoint_id = "",
        env_prefix = "",
        secret_name = "",
        generate = true,
        replace = false,
        allow_plain = false,
        plan_ready = false,
        local_secret_exists = false,
        preview_rows = "[]",
        warnings = "",
        steps = "",
    },
    reset_on = { "session" },
    init = function(vm: ServiceRemoteLinksVm)
        remote_links().start(vm)
    end,
    computed = {
        -- Texto JSON, como o `links` dos vínculos: uma tabela nova a cada
        -- passada nunca estabiliza.
        links = function(vm: ServiceRemoteLinksVm)
            return json.encode(
                Presentation.link_rows(links_of(vm), RemoteNetwork.servers())
            )
        end,
        links_count = function(vm: ServiceRemoteLinksVm)
            return #links_of(vm)
        end,
    },
    commands = {
        pick_server = function(vm: ServiceRemoteLinksVm, id: string)
            remote_links().pick_server(vm, id)
        end,
        pick_project = function(vm: ServiceRemoteLinksVm, id: string)
            remote_links().pick_project(vm, id)
        end,
        pick_service = function(vm: ServiceRemoteLinksVm, id: string)
            remote_links().pick_service(vm, id)
        end,
        refresh_servers = function(vm: ServiceRemoteLinksVm)
            remote_links().refresh_servers(vm)
        end,
        preview = function(vm: ServiceRemoteLinksVm)
            remote_links().preview(vm)
        end,
        save = function(vm: ServiceRemoteLinksVm)
            remote_links().save(vm)
        end,
        remove = function(
            _vm: ServiceRemoteLinksVm,
            server_id: string,
            service_id: string
        )
            remote_links().delete(server_id, service_id)
        end,
    },
}
