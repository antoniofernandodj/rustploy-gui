--!strict
-- handlers/platform/new_registry_token.luau — cria o token do registry, mostra o
-- comando de login e grava o arquivo com o segredo.

local Api = require("../../infra/net/api")
local Helpers = require("../../support/helpers")
local Download = require("../../infra/download")

local M = {}

local function client(): Api.Client?
    local url = ctx.api_url or ""
    if url == "" then
        return nil
    end
    return Api.new(url, ctx.api_token)
end

function M.create(form: any, title: string, access_scope: string): ()
    local api = client()
    if not api then
        ctx.new_registry_token_error =
            i18n.tr("sem conexão — reabra a janela pelo app")
        return
    end
    local name = Helpers.trim(title)
    ctx.new_registry_token_error = ""
    ctx.new_registry_token_message = i18n.tr("criando…")
    ctx.new_registry_token_busy = true

    local registry_token_create_ok, registry_token_create_response =
        api:rpc_checked {
            RegistryTokenCreate = {
                name = name,
                scope = access_scope,
            },
        }
    ctx.new_registry_token_busy = false
    if not registry_token_create_ok then
        ctx.new_registry_token_message = ""
        ctx.new_registry_token_error = "erro: "
            .. tostring(registry_token_create_response)
        return
    end

    local created = (
        type(registry_token_create_response) == "table"
        and registry_token_create_response.RegistryTokenCreated
    ) or {}
    local secret = created.secret or ""
    local login_line = string.format(
        "docker login %s -u %s -p %s",
        ctx.registry_host,
        created.name or name,
        secret
    )
    form.login_line = login_line
    ctx.new_registry_token_step = "reveal"

    -- O segredo só existe nesta resposta: grava o arquivo em Downloads na hora
    -- (sem diálogo).
    local day = os.date("%Y%m%d")
    local safe_host =
        string.gsub(tostring(ctx.registry_host), "[^%w%.%-]+", "_")
    local token_name = created.name or name
    local saved, where = Download.save(
        string.format(
            "rustploy-registry-token-%s-%s-%s.txt",
            token_name,
            safe_host,
            day
        ),
        string.format(
            "# Rustploy — token do registry (%s)\n"
                .. "# Guarde em um cofre: o segredo não é mostrado de novo.\n"
                .. "registry: %s\nusuário: %s\ntoken: %s\n\n%s\n",
            tostring(access_scope),
            tostring(ctx.registry_host),
            token_name,
            secret,
            login_line
        ),
        i18n.tr("Salvar o token do registry")
    )
    ctx.new_registry_token_message = if saved
        then i18n.tr("salvo em ") .. where
        else where

    -- Avisa a janela principal já — não espera o "Fechar" (o usuário pode
    -- demorar pra copiar o segredo, ou nunca fechar explicitamente).
    broadcast("registry_token_created", { name = created.name or name })
end

return M
