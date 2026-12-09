--!strict
local SECRET_MODULES: { [string]: string } = {
    project = "../../scripts/handlers/projects/secrets",
    service = "../../scripts/handlers/services/services",
    job = "../../scripts/handlers/jobs/job_env_core",
}

return {
    state = {
        secret_name = "",
        secret_value = "",
        name_failure = "",
        value_failure = "",
    },
    reset_on = { "owner" },
    commands = {
        submit = function(vm)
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
            local owner = require(SECRET_MODULES[vm.props.scope])
            if owner.add_secret(name, vm.secret_value) then
                vm.secret_name = ""
                vm.secret_value = ""
            end
        end,
    },
}
