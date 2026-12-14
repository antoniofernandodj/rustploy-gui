--!strict
local EnvOwner = require("../../scripts/handlers/env_owner")

return {
    state = {
        secret_name = "",
        secret_value = "",
        name_failure = "",
        value_failure = "",
    },
    reset_on = { "owner" },
    commands = {
        submit = function(vm: ComponentsAddSecretFormVm)
            local name = (string.gsub(vm.secret_name, "^%s*(.-)%s*$", "%1"))
            vm.name_failure = if name == ""
                then i18n.tr("informe um nome")
                else ""
            vm.value_failure = if vm.secret_value == ""
                then i18n.tr("informe um valor")
                else ""
            if name == "" or vm.secret_value == "" then
                toast {
                    message = i18n.tr("Preencha nome e valor do secret"),
                    kind = "warning",
                }
                return
            end
            if EnvOwner.add_secret(vm.props.scope, name, vm.secret_value) then
                vm.secret_name = ""
                vm.secret_value = ""
            end
        end,
    },
}
