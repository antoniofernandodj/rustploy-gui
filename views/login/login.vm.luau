--!strict
local Stores = require("../scripts/infra/screen_stores")
local Connection = require("../scripts/handlers/shell/connection")
local AccessKey = require("../scripts/domain/access_key")
local SavedServers = require("../scripts/domain/saved_servers")

local function language()
    return require("../scripts/handlers/settings/language")
end

local function settings()
    return require("../scripts/handlers/settings/settings")
end

-- "conecta em host:porta" (o texto do teste connection.test.luau o lê) e o
-- par host/porta separados, para o chip do cabeçalho e a caixa verde do login
-- (o endereço decodificado é "host:porta"; sem porta reconhecível, a porta
-- fica vazia e o host leva tudo).
local function target_of(token: string): string
    local decoded_key = AccessKey.decode(token)
    return if decoded_key
        then i18n.tr("conecta em ") .. decoded_key.address
        else ""
end

local function target_parts(token: string): (string, string)
    local decoded_key = AccessKey.decode(token)
    if not decoded_key then
        return "", ""
    end
    local host, port = string.match(decoded_key.address, "^(.+):(%d+)$")
    if host and port then
        return host, port
    end
    return decoded_key.address, ""
end

-- Tudo o que o campo mostra deriva do token digitado e da lista salva.
local function refresh(vm: LoginVm): ()
    vm.saved_servers = SavedServers.options_json()
    vm.server_choice = SavedServers.choice_for(vm.token)
    vm.target = target_of(vm.token)
    vm.target_host, vm.target_port = target_parts(vm.token)
end

return {
    store = Stores.of(Stores.login, Stores.updates_shared, Stores.language),
    state = {
        token = "",
        server_choice = "",
        saved_servers = "[]",
        target = "",
        target_host = "",
        target_port = "",
        token_error = "",
        show_token = false,
    },
    init = function(vm: LoginVm)
        -- O último servidor usado (o app o semeia no boot).
        vm.token = tostring(Stores.login.access_key)
        refresh(vm)
    end,
    commands = {
        language_select_english = function(_vm: LoginVm)
            language().language_select_english()
        end,
        language_select_portuguese = function(_vm: LoginVm)
            language().language_select_portuguese()
        end,
        update_app_cancel = function(_vm: LoginVm)
            settings().update_app_cancel()
        end,
        update_app_apply = function(_vm: LoginVm)
            settings().update_app_apply()
        end,
        -- Campo do token (cada tecla/colagem) e o `<select>` de servidores
        -- salvos, cujo valor é o próprio token.
        type_token = function(vm: LoginVm, value: string)
            vm.token = value
            vm.token_error = ""
            refresh(vm)
        end,
        -- Remove da lista o servidor do token atual e limpa o campo.
        forget = function(vm: LoginVm)
            local confirmed = confirm {
                title = i18n.tr("Esquecer este servidor?"),
                message = i18n.tr(
                    "O endereço e o token salvos deste servidor serão "
                        .. "apagados deste computador. Para entrar de novo, "
                        .. "você vai precisar do token de conexão."
                ),
                confirm_label = i18n.tr("Esquecer"),
                destructive = true,
            }
            if not confirmed then
                return
            end
            SavedServers.forget(vm.token)
            vm.token = ""
            vm.token_error = ""
            refresh(vm)
        end,
        -- Mostra/esconde o token no campo (o padrão é mascarado).
        toggle_show_token = function(vm: LoginVm)
            vm.show_token = not vm.show_token
        end,
        submit = function(vm: LoginVm)
            vm.token_error = Connection.connect_with(vm.token) or ""
        end,
    },
}
