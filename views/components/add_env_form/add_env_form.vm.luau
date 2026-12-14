--!strict
local Stores = require("../../scripts/infra/screen_stores")
local EnvOwner = require("../../scripts/handlers/env_owner")

return {
    store = Stores.of(Stores.add_env_form_shared, Stores.env_secret_options),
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
        use_secret = function(vm: ComponentsAddEnvFormVm, checked)
            vm.from_secret = tostring(checked) == "true"
            vm.env_value = ""
        end,
        submit = function(vm: ComponentsAddEnvFormVm)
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
            if
                EnvOwner.add_env(
                    vm.props.scope,
                    key,
                    vm.env_value,
                    vm.from_secret
                )
            then
                vm.env_key = ""
                vm.env_value = ""
                vm.from_secret = false
            end
        end,
    },
}
