--!strict
-- backups.vm.luau — Settings → Backups: o formulário do destino S3. Ao abrir a
-- aba lê o destino gravado; a chave secreta nunca volta do daemon (o campo
-- fica vazio e, vazio, mantém a que já está lá). A webui faz o mesmo em
-- `webui/`.

local Protocol = require("../../../scripts/types/protocol")
local BackupDestination = require("../../../scripts/domain/backup_destination")

local function api()
    return require("../../../scripts/infra/state").api
end

local function form(vm: HomeSettingsBackupsVm): BackupDestination.Form
    return {
        endpoint = vm.endpoint,
        region = vm.region,
        bucket = vm.bucket,
        prefix = vm.prefix,
        path_style = vm.path_style,
        access_key = vm.s3_access_key,
        secret_key = vm.secret_key,
    }
end

-- Espalha o que o daemon devolveu (sem a chave secreta) no formulário.
local function apply_view(
    vm: HomeSettingsBackupsVm,
    view: Protocol.BackupDestinationView
)
    vm.configured = view.configured == true
    vm.secret_set = view.secret_set == true
    vm.recovery_missing = view.recovery_configured ~= true
    vm.secret_key = ""
    if view.configured == true then
        vm.endpoint = view.endpoint or ""
        vm.region = view.region or ""
        vm.bucket = view.bucket or ""
        vm.prefix = view.prefix or ""
        vm.path_style = view.path_style == true
        vm.s3_access_key = view.access_key or ""
    end
end

local function failed(vm: HomeSettingsBackupsVm, problem: string)
    vm.message = i18n.tr("erro: ") .. problem
    toast { message = problem, kind = "error" }
end

local function recovery_key()
    return require("../../../scripts/handlers/settings/recovery_key")
end

return {
    state = {
        endpoint = "",
        region = "us-east-1",
        bucket = "",
        prefix = "",
        path_style = true,
        s3_access_key = "",
        secret_key = "",
        configured = false,
        secret_set = false,
        recovery_missing = false,
        message = "",
    },

    init = function(vm: HomeSettingsBackupsVm)
        local client = api()
        if not client then
            return
        end
        local view = BackupDestination.get(client)
        if view ~= nil then
            apply_view(vm, view)
        end
    end,

    commands = {
        recovery_key_open = function(_vm: HomeSettingsBackupsVm)
            recovery_key().recovery_key_open()
        end,
        save = function(vm: HomeSettingsBackupsVm)
            local client = api()
            if not client then
                return
            end
            vm.message = i18n.tr("salvando…")
            local view, problem = BackupDestination.set(client, form(vm))
            if view == nil then
                failed(vm, problem or "")
                return
            end
            apply_view(vm, view)
            vm.message = i18n.tr("destino salvo")
            toast {
                message = i18n.tr("Destino de backup salvo"),
                kind = "success",
            }
        end,

        test_connection = function(vm: HomeSettingsBackupsVm)
            local client = api()
            if not client then
                return
            end
            vm.message = i18n.tr("testando a conexão…")
            local problem = BackupDestination.test(client, form(vm))
            if problem ~= nil then
                failed(vm, problem)
                return
            end
            vm.message = i18n.tr("conexão funcionando")
            toast {
                message = i18n.tr("Conexão com o S3 funcionando"),
                kind = "success",
            }
        end,

        clear = function(vm: HomeSettingsBackupsVm)
            local client = api()
            if not client then
                return
            end
            if
                not confirm {
                    title = i18n.tr("Remover o destino de backup?"),
                    message = i18n.tr(
                        "Os backups que já estão no S3 continuam lá. Os "
                            .. "próximos não "
                            .. "serão enviados até você configurar outro "
                            .. "destino."
                    ),
                    confirm_label = i18n.tr("Remover"),
                    destructive = true,
                }
            then
                return
            end
            local problem = BackupDestination.clear(client)
            if problem ~= nil then
                failed(vm, problem)
                return
            end
            vm.configured = false
            vm.secret_set = false
            vm.secret_key = ""
            vm.message = i18n.tr("destino removido")
            toast {
                message = i18n.tr("Destino de backup removido"),
                kind = "success",
            }
        end,
    },
}
