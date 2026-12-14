--!strict
local H = {}

local Protocol = require("../../scripts/types/protocol")
local Links = require("../../scripts/handlers/services/link_form")

local Helpers = require("../../scripts/support/helpers")
local format = require("../../scripts/presentation/format")
local State = require("../../scripts/infra/state")

-- O spec chega como prop (JSON, do store `shell`): decodifica uma vez por
-- cálculo.
local function spec_of(vm: ServiceLinksVm): Protocol.ServiceSpec
    return require("../../scripts/domain/service_spec").from_prop(
        vm.props.spec
    )
end

local function origins_of(spec: Protocol.ServiceSpec): { [string]: string }
    local project_env = {}
    for _, project in ipairs(State.snap and State.snap.projects or {}) do
        if project.id == spec.project_id then
            project_env = project.env_vars or {}
        end
    end
    return format.typed_env_origins(spec, project_env)
end

-- O vínculo que o formulário descreve; `nil` sem serviço escolhido.
function H.build(form: ServiceLinksVm): Protocol.ServiceLink?
    local target_id = Helpers.trim(form.target_id)
    if target_id == "" then
        return nil
    end
    local kind: string = form.target_kind
    local link: Protocol.ServiceLink = { service_id = target_id }
    local prefix = string.upper(Helpers.trim(form.env_prefix))
    if prefix ~= "" then
        link.env_prefix = prefix
    end
    -- Recurso: o daemon valida o nome e cria no próximo deploy.
    local resource_name = if kind ~= ""
        then string.lower(Helpers.trim(form.resource_name))
        else ""
    if resource_name ~= "" then
        link.resource = {
            name = resource_name,
            public_read = kind == "bucket" and form.public_read,
        }
    end
    -- Só os nomes mexidos (em branco + entregar = o padrão, fica fora), e só
    -- os sufixos que este tipo de serviço entrega.
    local env_names: { [string]: string } = {}
    for _, suffix in ipairs(format.link_suffixes(kind, kind ~= "")) do
        local key = string.lower(suffix)
        local typed = string.upper(Helpers.trim(form["name_" .. key]))
        if not form["deliver_" .. key] then
            env_names[suffix] = ""
        elseif typed ~= "" then
            env_names[suffix] = typed
        end
    end
    if next(env_names) ~= nil then
        link.env_names = env_names
    end
    return link
end

local Mod = require("../../scripts/handlers/services/services")

-- "Este serviço usa ...": acrescenta (ou substitui) o vínculo montado pelo
-- formulário. O daemon valida (outro projeto só banco compartilhado, trava,
-- ciclo) e concede o acesso entre projetos.
function H.add_link(link: Protocol.ServiceLink?): ()
    if not link then
        return
    end
    Mod.with_spec(function(spec: Protocol.ServiceSpec): ()
        local kept = json.array {}
        for _, existing in ipairs(spec.links or {}) do
            table.insert(kept, existing)
        end
        -- Editar mantém a posição do vínculo; adicionar põe no fim.
        local position = nil
        for index, existing in ipairs(kept) do
            if existing.service_id == link.service_id then
                position = index
            end
        end
        if position then
            kept[position] = link
        else
            table.insert(kept, link)
        end
        spec.links = kept
    end)
end

function H.link_delete(target_id: string): ()
    if
        not confirm {
            title = i18n.tr("Desfazer o vínculo?"),
            message = i18n.tr(
                "Este serviço deixa de esperar o outro subir e, no próximo "
                    .. "deploy, deixa de receber as variáveis de conexão "
                    .. "dele. As variáveis que você digitou continuam."
            ),
            confirm_label = i18n.tr("Desfazer vínculo"),
            destructive = true,
        }
    then
        return
    end
    Mod.with_spec(function(spec: Protocol.ServiceSpec): ()
        local kept = json.array {}
        for _, link in ipairs(spec.links or {}) do
            if link.service_id ~= target_id then
                table.insert(kept, link)
            end
        end
        spec.links = kept
    end)
end

return {
    state = {
        editing = "",
        editing_title = "",
        target_id = "",
        target_kind = "",
        env_prefix = "",
        resource_name = "",
        public_read = false,
        link_options = "[]",
        name_host = "",
        deliver_host = true,
        name_port = "",
        deliver_port = true,
        name_url = "",
        deliver_url = true,
        name_bucket = "",
        deliver_bucket = true,
        name_database = "",
        deliver_database = true,
    },
    reset_on = { "session" },
    -- As opções do select são `state` (um derivado não se liga a `::options`):
    -- o `init` roda de novo a cada `session`, isto é, a cada spec novo.
    init = function(vm: ServiceLinksVm)
        vm.link_options = format.link_options(
            spec_of(vm),
            tostring(vm.props.service_id or ""),
            State.last_pairs
        )
    end,
    computed = {
        links = function(vm: ServiceLinksVm)
            local spec = spec_of(vm)
            return format.link_rows(spec, State.last_pairs, origins_of(spec))
        end,
        links_count = function(vm: ServiceLinksVm)
            return #(spec_of(vm).links or {})
        end,
        hint_host = function(vm: ServiceLinksVm)
            return Links.hint(vm, "HOST")
        end,
        warn_host = function(vm: ServiceLinksVm)
            return Links.warning(vm, "HOST")
        end,
        hint_port = function(vm: ServiceLinksVm)
            return Links.hint(vm, "PORT")
        end,
        warn_port = function(vm: ServiceLinksVm)
            return Links.warning(vm, "PORT")
        end,
        hint_url = function(vm: ServiceLinksVm)
            return Links.hint(vm, "URL")
        end,
        warn_url = function(vm: ServiceLinksVm)
            return Links.warning(vm, "URL")
        end,
        hint_bucket = function(vm: ServiceLinksVm)
            return Links.hint(vm, "BUCKET")
        end,
        warn_bucket = function(vm: ServiceLinksVm)
            return Links.warning(vm, "BUCKET")
        end,
        hint_database = function(vm: ServiceLinksVm)
            return Links.hint(vm, "DATABASE")
        end,
        warn_database = function(vm: ServiceLinksVm)
            return Links.warning(vm, "DATABASE")
        end,
    },
    commands = {
        link_delete = function(_vm: ServiceLinksVm, arg: string)
            H.link_delete(arg)
        end,
        pick_target = function(vm: ServiceLinksVm, target_id: string)
            Links.pick(vm, target_id)
        end,
        edit = function(vm: ServiceLinksVm, target_id: string)
            Links.edit(vm, target_id)
        end,
        cancel = function(vm: ServiceLinksVm)
            vm:reset()
        end,
        add = function(vm: ServiceLinksVm)
            H.add_link(H.build(vm))
        end,
    },
}
