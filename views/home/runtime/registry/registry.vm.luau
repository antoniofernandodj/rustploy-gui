--!strict
-- registry.vm.luau — os botões de registry; a lógica está nos handlers.

local function registry(): any
    return require("../../../scripts/handlers/platform/registry")
end

return {
    state = {},
    commands = {
        registry_open_repo = function(_vm, arg: any)
            registry().open_repo(arg)
        end,
        registry_close_repo = function(_vm)
            registry().close_repo()
        end,
        registry_remove_tag = function(_vm, arg: any)
            registry().remove_tag(arg)
        end,
        registry_remove_repo = function(_vm, arg: any)
            registry().remove_repo(arg)
        end,
        registry_gc = function(_vm)
            registry().gc()
        end,
        registry_open_token_window = function(_vm)
            registry().open_token_window()
        end,
        registry_remove_token = function(_vm, arg: any)
            registry().remove_token(arg)
        end,
    },
}
