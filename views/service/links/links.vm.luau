--!strict
local Links = require("../../scripts/handlers/services/link_form")

local function links(): any
    return require("../../scripts/handlers/services/detail/links")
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
                Links.build(vm)
            )
        end,
    },
}
