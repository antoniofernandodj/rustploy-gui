--!strict
-- job_env_panel.vm.luau — os botões do painel de envs e secrets de um job; a
-- lógica e o estado do job aberto moram em handlers/jobs/job_env_core.luau.

local Stores = require("../../scripts/infra/screen_stores")
local function core()
    return require("../../scripts/handlers/jobs/job_env_core")
end

return {
    store = Stores.of(
        Stores.job_env_panel,
        Stores.job_env_panel_shared,
        Stores.selection_job
    ),
    state = {},
    commands = {
        toggle_text = function(_vm: ComponentsJobEnvPanelVm)
            core().text_toggle()
        end,
        save_dotenv = function(_vm: ComponentsJobEnvPanelVm)
            core().save_dotenv()
        end,
        reorder = function(
            _vm: ComponentsJobEnvPanelVm,
            reorder_json: string?
        )
            core().reorder(reorder_json)
        end,
        delete_env = function(_vm: ComponentsJobEnvPanelVm, key: string)
            core().delete(key)
        end,
        env_to_secret = function(_vm: ComponentsJobEnvPanelVm, key: string)
            core().env_to_secret(key)
        end,
        env_to_project = function(_vm: ComponentsJobEnvPanelVm, key: string)
            core().env_to_project(key)
        end,
        secret_to_env = function(_vm: ComponentsJobEnvPanelVm, name: string)
            core().secret_to_env(name)
        end,
        secret_to_project = function(
            _vm: ComponentsJobEnvPanelVm,
            name: string
        )
            core().secret_to_project(name)
        end,
        delete_secret = function(_vm: ComponentsJobEnvPanelVm, name: string)
            core().secret_delete(name)
        end,
        reveal_secret = function(_vm: ComponentsJobEnvPanelVm, name: string)
            core().secret_reveal(name)
        end,
        hide_secret = function(_vm: ComponentsJobEnvPanelVm, name: string)
            core().secret_hide(name)
        end,
        copy_secret = function(_vm: ComponentsJobEnvPanelVm, ref: string)
            core().secret_copy(ref)
        end,
    },
}
