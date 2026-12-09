--!strict
-- gitsync.vm.luau — os botões da tela; a lógica está nos handlers.

local function recovery_key(): any
    return require("../../../scripts/handlers/settings/recovery_key")
end

local function settings(): any
    return require("../../../scripts/handlers/settings/settings")
end

local function state_git(): any
    return require("../../../scripts/handlers/settings/state_git")
end

return {
    state = {},
    commands = {
        recovery_key_open = function(_vm)
            recovery_key().recovery_key_open()
        end,
        infra_download = function(_vm)
            settings().infra_download()
        end,
        state_git_resume = function(_vm)
            state_git().state_git_resume()
        end,
        state_git_resolve_remote = function(_vm)
            state_git().state_git_resolve_remote()
        end,
        state_git_resolve_local = function(_vm)
            state_git().state_git_resolve_local()
        end,
        state_git_dismiss_removal = function(_vm, arg: any)
            state_git().state_git_dismiss_removal(arg)
        end,
        state_git_allow_finding = function(_vm, arg: any)
            state_git().state_git_allow_finding(arg)
        end,
        state_git_block_again = function(_vm, arg: any)
            state_git().state_git_block_again(arg)
        end,
    },
}
