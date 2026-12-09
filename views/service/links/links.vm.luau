--!strict
local H = {}

local Links = require("../../scripts/handlers/services/link_form")

local function links(): any
    return require("../../scripts/handlers/services/detail/links")
end

local Helpers = require("../../scripts/support/helpers")
local format = require("../../scripts/presentation/format")

-- O vínculo que o formulário descreve; `nil` sem serviço escolhido.
function H.build(form: any): any
    local target_id = Helpers.trim(form.target_id)
    if target_id == "" then
        return nil
    end
    local kind: string = form.target_kind
    local link: any = { service_id = target_id }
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
    -- Só os nomes mexidos (em branco + entregar = o padrão, fica fora), e só os
    -- sufixos que este tipo de serviço entrega.
    local env_names = {}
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

return {
    state = {
        editing = "",
        editing_title = "",
        target_id = "",
        target_kind = "",
        env_prefix = "",
        resource_name = "",
        public_read = false,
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
    computed = {
        hint_host = function(vm)
            return Links.hint(vm, "HOST")
        end,
        warn_host = function(vm)
            return Links.warning(vm, "HOST")
        end,
        hint_port = function(vm)
            return Links.hint(vm, "PORT")
        end,
        warn_port = function(vm)
            return Links.warning(vm, "PORT")
        end,
        hint_url = function(vm)
            return Links.hint(vm, "URL")
        end,
        warn_url = function(vm)
            return Links.warning(vm, "URL")
        end,
        hint_bucket = function(vm)
            return Links.hint(vm, "BUCKET")
        end,
        warn_bucket = function(vm)
            return Links.warning(vm, "BUCKET")
        end,
        hint_database = function(vm)
            return Links.hint(vm, "DATABASE")
        end,
        warn_database = function(vm)
            return Links.warning(vm, "DATABASE")
        end,
    },
    commands = {
        link_delete = function(_vm, arg: any)
            links().link_delete(arg)
        end,
        pick_target = function(vm, target_id: string)
            Links.pick(vm, target_id)
        end,
        edit = function(vm, target_id: string)
            Links.edit(vm, target_id)
        end,
        cancel = function(vm)
            vm:reset()
        end,
        add = function(vm)
            require("../../scripts/handlers/services/services").add_link(
                H.build(vm)
            )
        end,
    },
}
