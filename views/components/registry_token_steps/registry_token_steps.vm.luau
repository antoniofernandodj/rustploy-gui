--!strict
-- registry_token_steps.vm.luau — a janela "Novo token do registry": cria o
-- token, mostra o comando de login e grava o arquivo com o segredo (que só
-- existe nesta resposta).

local Screens = require("../../scripts/infra/screen_stores")
local function trim(text: string): string
    return require("../../scripts/support/helpers").trim(text)
end

local function create(vm: any, title: string, access_scope: string)
    local url = Screens.api.api_url or ""
    if url == "" then
        Screens.registry_token_steps.new_registry_token_error =
            i18n.tr("sem conexão — reabra a janela pelo app")
        return
    end
    local api = require("../../scripts/infra/net/api").new(
        url,
        Screens.credential.api_token
    )
    local name = trim(title)
    Screens.registry_token_steps.new_registry_token_error = ""
    Screens.registry_token_steps.new_registry_token_message =
        i18n.tr("criando…")
    Screens.registry_token_steps.new_registry_token_busy = true

    local ok, response =
        require("../../scripts/domain/registry_api").token_create(
            api,
            name,
            access_scope
        )
    Screens.registry_token_steps.new_registry_token_busy = false
    if not ok then
        Screens.registry_token_steps.new_registry_token_message = ""
        Screens.registry_token_steps.new_registry_token_error = "erro: "
            .. tostring(response)
        return
    end

    local created = (
        type(response) == "table" and response.RegistryTokenCreated
    ) or {}
    local secret = created.secret or ""
    local token_name = created.name or name
    local login_line = string.format(
        "docker login %s -u %s -p %s",
        Screens.registry.registry_host,
        token_name,
        secret
    )
    vm.login_line = login_line
    Screens.registry_token_steps.new_registry_token_step = "reveal"

    -- O segredo só existe nesta resposta: grava o arquivo em Downloads na hora
    -- (sem diálogo).
    local safe_host = string.gsub(
        tostring(Screens.registry.registry_host),
        "[^%w%.%-]+",
        "_"
    )
    local saved, where = require("../../scripts/infra/download").save(
        string.format(
            "rustploy-registry-token-%s-%s-%s.txt",
            token_name,
            safe_host,
            os.date("%Y%m%d")
        ),
        string.format(
            "# Rustploy — token do registry (%s)\n"
                .. "# Guarde em um cofre: o segredo não é mostrado de novo.\n"
                .. "registry: %s\nusuário: %s\ntoken: %s\n\n%s\n",
            tostring(access_scope),
            tostring(Screens.registry.registry_host),
            token_name,
            secret,
            login_line
        ),
        i18n.tr("Salvar o token do registry")
    )
    Screens.registry_token_steps.new_registry_token_message = if saved
        then i18n.tr("salvo em ") .. where
        else where

    -- Avisa a janela principal já — não espera o "Fechar".
    broadcast("registry_token_created", { name = token_name })
end

return {
    store = Screens.registry_token_steps,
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
            create(vm, title, vm.access_scope :: string)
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
