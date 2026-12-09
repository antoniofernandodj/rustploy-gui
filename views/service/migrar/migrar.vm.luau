--!strict
local Migration = require("../../scripts/domain/migration")

local function migration(): any
    return require("../../scripts/handlers/services/detail/migration")
end

return {
    state = {
        database = "",
        destination = "",
        env_var = "",
    },
    reset_on = { "service_id", "default_database" },

    init = function(vm)
        vm.database = vm.props.default_database or ""
    end,

    commands = {
        migration_refresh = function(_vm)
            migration().migration_refresh()
        end,
        migration_rollback = function(_vm)
            migration().migration_rollback()
        end,
        migration_discard = function(_vm)
            migration().migration_discard()
        end,
        start = function(vm)
            if not Migration.complete(vm.database, vm.destination) then
                toast {
                    message = i18n.tr(
                        "Escolha o database de destino e informe o de origem"
                    ),
                    kind = "warning",
                }
                return
            end
            local confirmed = confirm {
                title = i18n.tr("Iniciar migração?"),
                message = i18n.tr(
                    "Os serviços do projeto que usam este banco serão parados durante "
                        .. "o dump/restore e subirão de novo no banco novo. O banco "
                        .. "antigo é mantido (parado) para rollback."
                ),
                confirm_label = i18n.tr("Migrar"),
            }
            if not confirmed then
                return
            end
            local failure = Migration.start(
                require("../../scripts/infra/state").api,
                vm.props.service_id,
                vm.database,
                vm.destination,
                vm.env_var
            )
            if failure ~= nil then
                toast { message = failure, kind = "error" }
                return
            end
            toast {
                message = i18n.tr(
                    "Migração iniciada — use Atualizar para acompanhar"
                ),
                kind = "success",
            }
            require("../../scripts/handlers/services/services").fetch_service_detail(
                vm.props.service_id
            )
        end,
    },
}
