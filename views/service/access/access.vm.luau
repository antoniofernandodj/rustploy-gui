--!strict
-- access.vm.luau — acessos do item da Infra aberto: tirá-lo da Infra, apagar
-- um banco/bucket e revogar o acesso de um projeto. A conversa com o daemon
-- está em domain/infra_store.

local Stores = require("../../scripts/infra/screen_stores")
local function store()
    return require("../../scripts/domain/infra_store")
end

local function api()
    return require("../../scripts/infra/state").api
end

local function confirmed(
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

-- `problem` é o erro da ação (nil = deu certo).
local function report(problem: string?, success_message: string)
    if problem == nil then
        toast { message = success_message, kind = "success" }
        require("../../scripts/presentation/infra_view").load()
    else
        toast { message = problem, kind = "error" }
    end
end

return {
    store = Stores.of(Stores.access, Stores.selection_service),
    state = {},
    commands = {
        infra_release = function(_vm: ServiceAccessVm, service_id: string)
            local item = store().item_by_id(service_id)
            local client = api()
            if not client or not item then
                return
            end
            if
                not confirmed(
                    string.format(i18n.tr("Tirar %s da Infra?"), item.name),
                    i18n.tr(
                        "Ele volta a ser um serviço do projeto. Dados e "
                            .. "acessos não mudam."
                    ),
                    i18n.tr("Tirar da Infra")
                )
            then
                return
            end
            report(
                store().release(client, service_id),
                i18n.tr("item devolvido ao projeto")
            )
        end,
        infra_remove = function(_vm: ServiceAccessVm, resource_id: string)
            local client = api()
            if not client then
                return
            end
            local item, resource = store().find_resource(resource_id)
            if not item or not resource then
                return
            end
            local message = if item.resource_kind == "Bucket"
                then i18n.tr(
                    "O projeto deixa de receber a variável. O bucket e os "
                        .. "arquivos continuam no armazenamento."
                )
                else i18n.tr("Os dados dele são apagados, sem volta.")
            if
                not confirmed(
                    string.format(i18n.tr("Apagar %s?"), resource.name),
                    message,
                    i18n.tr("Apagar")
                )
            then
                return
            end
            report(
                store().remove(client, resource_id),
                string.format(i18n.tr("%s removido"), resource.name)
            )
        end,
        -- `access` = "<serviço>|<projeto>".
        infra_revoke = function(_vm: ServiceAccessVm, access: string)
            local service_id, project_id = access:match("^([^|]+)|(.+)$")
            local client = api()
            if not client or not service_id or not project_id then
                return
            end
            if
                not confirmed(
                    string.format(
                        i18n.tr("Revogar o acesso de %s?"),
                        store().project_name(project_id)
                    ),
                    i18n.tr(
                        "Os serviços do projeto deixam de alcançar este item."
                    ),
                    i18n.tr("Revogar")
                )
            then
                return
            end
            report(
                store().revoke(client, service_id, project_id),
                i18n.tr("acesso revogado")
            )
        end,
    },
}
