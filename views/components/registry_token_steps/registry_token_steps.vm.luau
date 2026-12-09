--!strict
local Token = require("../../scripts/handlers/platform/new_registry_token")

return {
    state = {
        token_title = "",
        access_scope = "pull",
        title_failure = "",
        login_line = "",
    },
    commands = {
        submit = function(vm)
            local title = vm.token_title :: string
            if title:match("^%s*$") then
                vm.title_failure = i18n.tr("informe um nome")
                return
            end
            vm.title_failure = ""
            Token.create(vm, title, vm.access_scope)
        end,
        copy_login = function(vm)
            copy(vm.login_line)
            toast {
                message = i18n.tr("Copiado para a área de transferência"),
                kind = "success",
            }
        end,
    },
}
