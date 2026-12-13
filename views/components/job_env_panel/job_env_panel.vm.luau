--!strict
-- job_env_panel.vm.luau — os botões do painel de envs e secrets de um job; a
-- lógica e o estado do job aberto moram em handlers/jobs/job_env_core.luau.

local Screens = require("../../scripts/infra/screen_stores")
local function core(): any
    return require("../../scripts/handlers/jobs/job_env_core")
end

return {
    store = {
        Screens.job_env_panel,
        Screens.job_env_panel_shared,
        Screens.selection_job,
    },
    state = {},
    commands = {
        toggle_text = function(_vm)
            core().text_toggle()
        end,
        reorder = function(_vm, reorder_json: string?)
            core().reorder(reorder_json)
        end,
        delete_env = function(_vm, key: string)
            core().delete(key)
        end,
        env_to_secret = function(_vm, key: string)
            core().env_to_secret(key)
        end,
        env_to_project = function(_vm, key: string)
            core().env_to_project(key)
        end,
        secret_to_env = function(_vm, name: string)
            core().secret_to_env(name)
        end,
        secret_to_project = function(_vm, name: string)
            core().secret_to_project(name)
        end,
        delete_secret = function(_vm, name: string)
            core().secret_delete(name)
        end,
        reveal_secret = function(_vm, name: string)
            core().secret_reveal(name)
        end,
        hide_secret = function(_vm, name: string)
            core().secret_hide(name)
        end,
        copy_secret = function(_vm, ref: string)
            core().secret_copy(ref)
        end,
    },
}
