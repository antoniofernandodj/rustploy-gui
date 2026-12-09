--!strict
return {
    state = { shown = "" },
    reset_on = { "url" },
    init = function(vm)
        vm.shown = vm.props.url
    end,
    commands = {
        copy_url = function(vm)
            copy(vm.shown)
            toast {
                message = i18n.tr("Copiado para a área de transferência"),
                kind = "success",
            }
        end,
    },
}
