--!strict
-- settings.vm.luau — os botões da tela; a lógica está nos handlers.

local Stores = require("../../scripts/infra/screen_stores")
local H = {}

-- Item do menu vertical de Settings (home/settings.component.gv): abre a
-- seção.
function H.settings_tab_pick(id: string): ()
    Stores.settings.set("settings_tab", id)
end

return {
    store = Stores.of(
        Stores.settings,
        Stores.gitsync_form_shared,
        Stores.settings_shared
    ),
    -- Itens fixos das abas ({id,label}); montados no `init` para o i18n valer.
    state = { tabs = json.array({}) },
    init = function(vm: HomeSettingsVm)
        vm.tabs = json.array({
            { id = "web", label = "Web Server" },
            { id = "git", label = "Git" },
            { id = "maintenance", label = i18n.tr("Manutenção") },
            { id = "gitsync", label = i18n.tr("Sincronização") },
            { id = "backups", label = i18n.tr("Backups") },
            { id = "recoverykey", label = i18n.tr("Chave de recuperação") },
            { id = "recover", label = i18n.tr("Recuperar") },
            { id = "servers", label = i18n.tr("Servidores") },
            { id = "updates", label = i18n.tr("Atualizações") },
            { id = "language", label = i18n.tr("Idioma") },
        })
    end,
    commands = {
        settings_tab_pick = function(_vm: HomeSettingsVm, arg: string)
            H.settings_tab_pick(arg)
        end,
    },
}
