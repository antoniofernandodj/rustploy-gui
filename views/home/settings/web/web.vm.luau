--!strict
-- web.vm.luau — os botões da tela; a lógica está nos handlers.

local Stores = require("../../../scripts/infra/screen_stores")
local State = require("../../../scripts/infra/state")
local function copy()
    return require("../../../scripts/handlers/services/detail/copy")
end

return {
    store = Stores.of(Stores.web, Stores.settings_shared),
    state = {},
    commands = {
        copy_value = function(_vm: HomeSettingsWebVm, value: string)
            copy().copy_value(value)
        end,
        -- O token inteiro não vai para a tela (ela mostra o resumo): vem da
        -- sessão.
        copy_access_key = function(_vm: HomeSettingsWebVm)
            copy().copy_value(State.session.server_access_key)
        end,
        -- O token da API sozinho, para o formulário do claude.ai: o token de
        -- conexão (endereço + token) não serve ali.
        copy_api_token = function(_vm: HomeSettingsWebVm)
            local api = State.api
            copy().copy_value(if api and api.token then api.token else "")
        end,
    },
}
