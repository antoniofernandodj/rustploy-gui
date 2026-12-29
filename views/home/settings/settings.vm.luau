--!strict
-- settings.vm.luau — os botões da tela; a lógica está nos handlers.

local Stores = require("../../scripts/infra/screen_stores")

type Tab = { id: string, label: string, icon: string }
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
    state = { tabs = json.array({}) :: { Tab } },
    init = function(vm: HomeSettingsVm)
        vm.tabs = json.array({
            {
                id = "web",
                label = "Web Server",
                icon = "assets/icons/ex-globe.svg",
            },
            {
                id = "git",
                label = "Git",
                icon = "assets/icons/ex-link.svg",
            },
            {
                id = "maintenance",
                label = i18n.tr("Manutenção"),
                icon = "assets/icons/settings.svg",
            },
            {
                id = "gitsync",
                label = i18n.tr("Sincronização"),
                icon = "assets/icons/ex-go.svg",
            },
            {
                id = "email",
                label = i18n.tr("E-mail"),
                icon = "assets/icons/ex-mail.svg",
            },
            {
                id = "backups",
                label = i18n.tr("Backups"),
                icon = "assets/icons/ex-archive.svg",
            },
            {
                id = "recoverykey",
                label = i18n.tr("Chave de recuperação"),
                icon = "assets/icons/ex-key.svg",
            },
            {
                id = "recover",
                label = i18n.tr("Recuperar"),
                icon = "assets/icons/ex-arrow-left.svg",
            },
            {
                id = "servers",
                label = i18n.tr("Servidores"),
                icon = "assets/icons/ex-server.svg",
            },
            {
                id = "updates",
                label = i18n.tr("Atualizações"),
                icon = "assets/icons/ex-up.svg",
            },
            {
                id = "language",
                label = i18n.tr("Idioma"),
                icon = "assets/icons/ex-list.svg",
            },
        })
    end,
    commands = {
        settings_tab_pick = function(_vm: HomeSettingsVm, arg: string)
            H.settings_tab_pick(arg)
        end,
    },
}
