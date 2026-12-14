--!strict
-- registry_token_steps.vm.luau — a janela "Novo token do registry": cria o
-- token, mostra o comando de login e grava o arquivo com o segredo (que só
-- existe nesta resposta).

local Stores = require("../../scripts/infra/screen_stores")
local function trim(text: string): string
    return require("../../scripts/support/helpers").trim(text)
end

local function create(
    vm: ComponentsRegistryTokenStepsVm,
    title: string,
    access_scope: string
)
    local url = Stores.api.api_url or ""
    if url == "" then
        Stores.registry_token_steps.set {
            new_registry_token_error = i18n.tr(
                "sem conexão — reabra a janela pelo app"
            ),
        }
        return
    end
    local api = require("../../scripts/infra/net/api").new(
        url,
        Stores.credential.api_token
    )
    local name = trim(title)
    Stores.registry_token_steps.set {
        new_registry_token_error = "",
        new_registry_token_message = i18n.tr("criando…"),
        new_registry_token_busy = true,
    }

    local response, problem =
        require("../../scripts/domain/registry_api").token_create(
            api,
            name,
            access_scope
        )
    Stores.registry_token_steps.set { new_registry_token_busy = false }
    if not response then
        Stores.registry_token_steps.set {
            new_registry_token_message = "",
            new_registry_token_error = "erro: " .. tostring(problem),
        }
        return
    end

    local created = response.RegistryTokenCreated
    local secret = if created then created.secret else ""
    local token_name = if created then created.name else name
    local login_line = string.format(
        "docker login %s -u %s -p %s",
        Stores.registry.registry_host,
        token_name,
        secret
    )
    vm.login_line = login_line
    Stores.registry_token_steps.set { new_registry_token_step = "reveal" }

    -- O segredo só existe nesta resposta: grava o arquivo em Downloads na hora
    -- (sem diálogo).
    local safe_host =
        string.gsub(tostring(Stores.registry.registry_host), "[^%w%.%-]+", "_")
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
            tostring(Stores.registry.registry_host),
            token_name,
            secret,
            login_line
        ),
        i18n.tr("Salvar o token do registry")
    )
    Stores.registry_token_steps.set(
        "new_registry_token_message",
        if saved then i18n.tr("salvo em ") .. where else where
    )

    -- Avisa a janela principal já — não espera o "Fechar".
    broadcast("registry_token_created", { name = token_name })
end

return {
    store = Stores.registry_token_steps,
    -- A janela abre com a conexão e o host do registry semeados pelo pai
    -- (open_window({ data })); sem o host, vale o registry local.
    init = function(_vm: ComponentsRegistryTokenStepsVm)
        if Stores.registry.registry_host == "" then
            Stores.registry.set { registry_host = "127.0.0.1:5100" }
        end
        -- O passo, o erro e a mensagem começam no padrão do store.
        Stores.registry_token_steps.set {
            new_registry_token_scopes = {
                { id = "pull", label = i18n.tr("Somente leitura (pull)") },
                { id = "push", label = i18n.tr("Leitura e escrita (push)") },
            },
        }
    end,
    state = {
        token_title = "",
        access_scope = "pull",
        title_failure = "",
        login_line = "",
    },
    commands = {
        submit = function(vm: ComponentsRegistryTokenStepsVm)
            local title = vm.token_title :: string
            if title:match("^%s*$") then
                vm.title_failure = i18n.tr("informe um nome")
                return
            end
            vm.title_failure = ""
            create(vm, title, vm.access_scope :: string)
        end,
        copy_login = function(vm: ComponentsRegistryTokenStepsVm)
            copy(vm.login_line)
            toast {
                message = i18n.tr("Copiado para a área de transferência"),
                kind = "success",
            }
        end,
    },
}
