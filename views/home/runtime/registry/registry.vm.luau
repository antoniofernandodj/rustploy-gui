--!strict
-- registry.vm.luau — Runtime > Registry: navega repositório → tags (buscadas
-- sob demanda, não vêm no snapshot), remove tag/repositório, executa o GC e
-- revoga tokens de acesso (Basic auth; a lista é de
-- presentation/registry_view). A conversa com o daemon está em
-- domain/registry_api; o refresh do snapshot vem de handlers/shell/stream.

local Screens = require("../../../scripts/infra/screen_stores")
local Credential = Screens.credential
local RegistryStore = Screens.registry
local function api(): any
    return require("../../../scripts/infra/state").api
end

local function registry_api(): any
    return require("../../../scripts/domain/registry_api")
end

local function stream(): any
    return require("../../../scripts/handlers/shell/stream")
end

local function format(): any
    return require("../../../scripts/presentation/format")
end

local function confirm_removal(
    title: string,
    message: string,
    label: string
): boolean
    return confirm {
        title = title,
        message = message,
        confirm_label = label,
        destructive = true,
    }
end

local function open_repo(vm: any, name: string)
    local client = api()
    if not client then
        return
    end
    vm.selected_repo = name
    vm.tags_loading = true
    local ok, response = registry_api().tag_list(client, name)
    if ok and response.RegistryTags then
        vm.tags = format().registry_tags(response.RegistryTags)
        vm.tags_count = #response.RegistryTags
        vm.message = ""
    else
        vm.tags = json.array({})
        vm.tags_count = 0
        vm.message = i18n.tr("erro: ") .. tostring(response)
    end
    vm.tags_loading = false
end

local function close_repo(vm: any)
    vm.selected_repo = ""
    vm.tags = json.array({})
    vm.tags_count = 0
end

return {
    store = {
        Screens.executando_shared,
        Screens.registry,
        Screens.table_sort,
    },
    state = {
        selected_repo = "",
        tags = json.array({}),
        tags_count = 0,
        tags_loading = false,
        message = "",
    },
    commands = {
        registry_open_repo = function(vm, name: string)
            open_repo(vm, name)
        end,
        registry_close_repo = function(vm)
            close_repo(vm)
        end,
        registry_remove_tag = function(vm, tag_name: string)
            if
                not confirm_removal(
                    i18n.tr("Remover tag?"),
                    i18n.tr(
                        "A tag será removida. Se outra tag apontar pro mesmo "
                            .. "manifest "
                            .. "(mesma imagem), ela também é removida — o "
                            .. "delete é por "
                            .. "digest, não por tag. O disco é liberado pelo "
                            .. "botão "
                            .. '"Executar GC". Ação irreversível.'
                    ),
                    i18n.tr("Remover")
                )
            then
                return
            end
            local client = api()
            local repo = vm.selected_repo :: string
            if not client or repo == "" then
                return
            end
            vm.message = i18n.tr("removendo tag…")
            local ok, response =
                registry_api().tag_delete(client, repo, tag_name)
            if ok then
                vm.message = i18n.tr("removida")
                open_repo(vm, repo)
                stream().refresh_now()
            else
                vm.message = i18n.tr("erro: ") .. tostring(response)
            end
        end,
        registry_remove_repo = function(vm, name: string)
            if
                not confirm_removal(
                    i18n.tr("Remover repositório?"),
                    i18n.tr(
                        "Todas as tags e manifests do repositório serão "
                            .. "removidos. O "
                            .. 'disco é liberado pelo botão "Executar GC". '
                            .. "Ação "
                            .. "irreversível."
                    ),
                    i18n.tr("Remover")
                )
            then
                return
            end
            local client = api()
            if not client then
                return
            end
            vm.message = i18n.tr("removendo repositório…")
            local ok, response = registry_api().repo_delete(client, name)
            if ok then
                vm.message = i18n.tr("removido")
                if vm.selected_repo == name then
                    close_repo(vm)
                end
                stream().refresh_now()
            else
                vm.message = i18n.tr("erro: ") .. tostring(response)
            end
        end,
        -- Libera do disco o que nenhuma tag alcança (manifests pendurados,
        -- blobs órfãos, uploads abandonados); imagens com tag nunca são
        -- afetadas. Também roda sozinho 1x/dia no daemon.
        registry_gc = function(vm)
            local message = i18n.tr(
                "Remove do disco blobs e manifests que nenhuma tag referencia "
                    .. "(sobras "
                    .. "de remoções e de tags republicadas) e uploads "
                    .. "abandonados há "
                    .. "mais de 24h. Imagens com tag não são afetadas."
            )
            -- Com a retenção ligada o GC manual também a aplica: a confirmação
            -- tem de dizer.
            if RegistryStore.registry_retention_saved_enabled == true then
                message = message
                    .. " "
                    .. string.format(
                        i18n.tr(
                            "A retenção de tags está ligada: as tags além das "
                                .. "%s mais "
                                .. "recentes de cada repositório também serão "
                                .. "apagadas (menos as que um serviço usa)."
                        ),
                        tostring(
                            RegistryStore.registry_retention_saved_keep_last
                                or "10"
                        )
                    )
            end
            if
                not confirm_removal(
                    i18n.tr("Executar GC?"),
                    message,
                    i18n.tr("Executar")
                )
            then
                return
            end
            local client = api()
            if not client then
                return
            end
            vm.message = i18n.tr("executando GC…")
            local ok, response = registry_api().gc(client)
            if ok and response.RegistryGcResult then
                vm.message = string.format(
                    i18n.tr("GC: %d arquivo(s) removido(s) · %s liberados"),
                    response.RegistryGcResult.blobs_removed or 0,
                    format().format_bytes(
                        response.RegistryGcResult.bytes_freed or 0
                    )
                )
                stream().refresh_now()
            else
                vm.message = i18n.tr("erro: ") .. tostring(response)
            end
        end,
        -- Abre a janela separada de criação (o segredo só aparece lá, uma
        -- vez).
        registry_open_token_window = function(_vm)
            local host = RegistryStore.registry_host
            open_window {
                component = "new_registry_token",
                size = "480 420",
                decorations = false,
                resizable = false,
                data = {
                    ["store.api.api_url"] = Screens.api.api_url or "",
                    ["store.credential.api_token"] = Credential.api_token
                        or "",
                    ["store.registry.registry_host"] = if host ~= ""
                        then host
                        else "127.0.0.1:5100",
                },
            }
        end,
        registry_remove_token = function(vm, name: string)
            if
                not confirm_removal(
                    i18n.tr("Revogar token?"),
                    i18n.tr(
                        "Qualquer `docker login`/push/pull usando esse token "
                            .. "deixa de "
                            .. "funcionar imediatamente. Ação irreversível."
                    ),
                    i18n.tr("Revogar")
                )
            then
                return
            end
            local client = api()
            if not client then
                return
            end
            vm.message = i18n.tr("revogando token…")
            local ok, response = registry_api().token_revoke(client, name)
            if ok then
                vm.message = i18n.tr("token revogado")
                local RegistryView =
                    require("../../../scripts/presentation/registry_view")
                RegistryView.refresh_tokens()
            else
                vm.message = i18n.tr("erro: ") .. tostring(response)
            end
        end,
    },
}
