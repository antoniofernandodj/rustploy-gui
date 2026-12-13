--!strict
local Screens = require("../../scripts/infra/screen_stores")
local ENV_MODULES: { [string]: string } = {
    project = "../../scripts/handlers/projects/projects",
    service = "../../scripts/handlers/services/services",
    job = "../../scripts/handlers/jobs/job_env_core",
}

return {
    store = { Screens.add_env_form_shared, Screens.env_secret_options },
    state = {
        env_key = "",
        env_value = "",
        from_secret = false,
        key_failure = "",
    },
    reset_on = { "owner" },
    commands = {
        -- Com on_toggle o motor não grava sozinho. Num modo o valor é o texto
        -- digitado, no outro o NOME do secret.
        use_secret = function(vm, checked)
            vm.from_secret = tostring(checked) == "true"
            vm.env_value = ""
        end,
        submit = function(vm)
            local key = (string.gsub(vm.env_key, "^%s*(.-)%s*$", "%1"))
            vm.key_failure = if key == ""
                then i18n.tr("Informe a chave (KEY)")
                else ""
            if key == "" then
                toast {
                    message = i18n.tr("Informe a chave (KEY)"),
                    kind = "warning",
                }
                return
            end
            local owner = require(ENV_MODULES[vm.props.scope])
            if owner.add_env(key, vm.env_value, vm.from_secret) then
                vm.env_key = ""
                vm.env_value = ""
                vm.from_secret = false
            end
        end,
    },
}
