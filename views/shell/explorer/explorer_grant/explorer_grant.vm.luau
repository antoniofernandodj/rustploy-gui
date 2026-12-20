--!strict
-- explorer_grant.vm.luau — os campos do diálogo "Dar acesso"; a lógica está em
-- handlers/shell/explorer_grant.luau.

local Stores = require("../../../scripts/infra/screen_stores")

local function grant()
    return require("../../../scripts/handlers/shell/explorer_grant")
end

return {
    store = Stores.explorer_grant,
    state = {
        name = "",
        env = "",
        limit = "",
        timeout = "",
        overwrite = false,
        skip_env = false,
    },
    reset_on = { "session" },
    commands = {
        submit = function(vm: ShellExplorerExplorerGrantVm)
            grant().submit {
                name = vm.name,
                options = {
                    env = vm.env,
                    limit = vm.limit,
                    timeout = vm.timeout,
                    overwrite = vm.overwrite,
                    skip_env = vm.skip_env,
                },
            }
        end,
        open_existing = function(_vm: ShellExplorerExplorerGrantVm)
            grant().open_existing()
        end,
        cancel = function(_vm: ShellExplorerExplorerGrantVm)
            grant().close()
        end,
    },
}
