--!strict
-- settings.vm.luau — os botões da tela; a lógica está nos handlers.


local H = {}

-- Item do menu vertical de Settings (home/settings.component.gv): abre a
-- seção.
function H.settings_tab_pick(id: string): ()
    ctx.settings_tab = id
end

return {
    state = {},
    commands = {
        settings_tab_pick = function(_vm, arg: any)
            H.settings_tab_pick(arg)
        end,
    },
}
