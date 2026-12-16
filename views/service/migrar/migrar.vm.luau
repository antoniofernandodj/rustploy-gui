--!strict
local Stores = require("../../scripts/infra/screen_stores")
local H = {}

local Migration = require("../../scripts/domain/migration")

local Mod = require("../../scripts/handlers/services/services")
local State = require("../../scripts/infra/state")

function H.migration_refresh(): ()
    Mod.fetch_service_detail(Stores.selection_service.selected_service)
end

function H.migration_rollback(): ()
    local confirmed = confirm {
        title = i18n.tr("Reverter a migração?"),
        message = i18n.tr(
            "A app volta ao banco antigo. O que foi escrito no banco novo "
                .. "depois da migração se perde."
        ),
        confirm_label = i18n.tr("Reverter"),
        destructive = true,
    }
    local api = State.api
    if not confirmed or not api then
        return
    end
    local migration_rollback_ok, migration_rollback_response =
        api:rpc_checked {
            MigrationRollback = {
                id = State.session.migration_id,
            },
        }
    if not migration_rollback_ok then
        toast {
            message = tostring(migration_rollback_response),
            kind = "error",
        }
    end
    Mod.fetch_service_detail(Stores.selection_service.selected_service)
end

function H.migration_discard(): ()
    local confirmed = confirm {
        title = i18n.tr("Descartar o banco antigo?"),
        message = i18n.tr(
            "O serviço do banco antigo é removido, com os dados dele. Sem "
                .. "volta."
        ),
        confirm_label = i18n.tr("Descartar"),
        destructive = true,
    }
    local api = State.api
    if not confirmed or not api then
        return
    end
    local migration_discard_ok, migration_discard_response = api:rpc_checked {
        MigrationDiscard = {
            id = State.session.migration_id,
        },
    }
    if not migration_discard_ok then
        toast {
            message = tostring(migration_discard_response),
            kind = "error",
        }
        return
    end
    -- O Explorador volta sozinho à pasta de cima quando o item some.
    if Stores.navigation.view ~= "explorer" then
        Stores.navigation.set { view = "projects" }
    end
    Stores.selection_service.set { selected_service = "" }
    toast { message = i18n.tr("Banco antigo descartado"), kind = "success" }
end

return {
    store = Stores.migrar,
    state = {
        database = "",
        destination = "",
        env_var = "",
    },
    reset_on = { "service_id", "default_database" },

    init = function(vm: ServiceMigrarVm)
        vm.database = vm.props.default_database or ""
    end,

    commands = {
        migration_refresh = function(_vm: ServiceMigrarVm)
            H.migration_refresh()
        end,
        migration_rollback = function(_vm: ServiceMigrarVm)
            H.migration_rollback()
        end,
        migration_discard = function(_vm: ServiceMigrarVm)
            H.migration_discard()
        end,
        start = function(vm: ServiceMigrarVm)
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
                    "Os serviços do projeto que usam este banco serão parados "
                        .. "durante "
                        .. "o dump/restore e subirão de novo no banco novo. O "
                        .. "banco "
                        .. "antigo é mantido (parado) para rollback."
                ),
                confirm_label = i18n.tr("Migrar"),
            }
            local api = require("../../scripts/infra/state").api
            if not confirmed or not api then
                return
            end
            local failure = Migration.start(
                api,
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
            local Services =
                require("../../scripts/handlers/services/services")
            Services.fetch_service_detail(vm.props.service_id)
        end,
    },
}
