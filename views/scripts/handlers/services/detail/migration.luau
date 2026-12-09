--!strict
--!nolint FunctionUnused
-- handlers/services/detail/migration.luau — migração para banco compartilhado (aba Migrar).
-- Parte de handlers/services/services.luau (a fachada); as funções ficam em `M`
-- (detail/hub.luau), a tabela única que os consumidores e os testes enxergam.

local Common = require("common")
local State = require("../../../infra/state")
local SHAREABLE = Common.SHAREABLE
local M = require("hub")

local STEP_ICON = {
    ok = "✓",
    running = "…",
    failed = "✗",
    skipped = "–",
    pending = "·",
}

local function default_source_database(
    spec: any,
    project_env: { any }?
): string
    -- Serviço primeiro, depois o projeto (mesma precedência do deploy).
    for _, vars in ipairs({ spec.env_vars or {}, project_env or {} }) do
        for _, key in ipairs({ "POSTGRES_DB", "MYSQL_DATABASE" }) do
            for _, variable in ipairs(vars) do
                if
                    variable.key == key
                    and variable.value
                    and variable.value.Plain
                then
                    return variable.value.Plain
                end
            end
        end
    end
    return ""
end

function M.load_migration_state(
    spec: any,
    service_id: string,
    project_env: { any }?
): ()
    local api = State.api
    local kind = spec.product and string.lower(spec.product) or ""
    local can_migrate = SHAREABLE[kind] == true
        and spec.source.Compose ~= nil
        and spec.shared == nil
    ctx.service_can_migrate = can_migrate and true or false
    ctx.migration_has = false
    ctx.migration_can_finish = false
    if not can_migrate or not api then
        if ctx.tab == "migrar" then
            ctx.tab = "general"
        end
        return
    end
    for _, key in ipairs({
        "migration_status",
        "migration_id",
        "migration_message",
    }) do
        if ctx[key] == nil then
            ctx[key] = ""
        end
    end
    ctx.migration_default_database = default_source_database(spec, project_env)
    local managed_database_list_all_ok, managed_database_list_all_response =
        api:rpc("ManagedDatabaseListAll")
    local dests = {}
    if
        managed_database_list_all_ok
        and managed_database_list_all_response.ManagedDatabases
    then
        for _, managed_database in
            ipairs(managed_database_list_all_response.ManagedDatabases)
        do
            if managed_database.project_id == spec.project_id then
                table.insert(dests, {
                    id = managed_database.id,
                    name = managed_database.name
                        .. " ("
                        .. managed_database.env_var
                        .. ")",
                })
            end
        end
    end
    ctx.migration_destinations = json.array(dests)
    local migration_list_ok, migration_list_response =
        api:rpc { MigrationList = { project_id = spec.project_id } }
    if migration_list_ok and migration_list_response.Migrations then
        for _, migration in ipairs(migration_list_response.Migrations) do
            if migration.source_service_id == service_id then
                local steps = {}
                for _, step in ipairs(migration.steps) do
                    table.insert(steps, {
                        name = step.name,
                        icon = STEP_ICON[step.state] or "·",
                        detail = step.detail or "",
                    })
                end
                ctx.migration_steps = json.array(steps)
                ctx.migration_status = migration.status
                ctx.migration_id = migration.id
                ctx.migration_has = true
                ctx.migration_can_finish = migration.status == "Completed"
                        and true
                    or false
                return
            end
        end
    end
end

function M.migration_refresh(): ()
    M.fetch_service_detail(ctx.selected_service)
end

function M.migration_rollback(): ()
    local confirmed = confirm {
        title = i18n.tr("Reverter a migração?"),
        message = i18n.tr(
            "A app volta ao banco antigo. O que foi escrito no banco novo "
                .. "depois da migração se perde."
        ),
        confirm_label = i18n.tr("Reverter"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    local migration_rollback_ok, migration_rollback_response =
        State.api:rpc_checked {
            MigrationRollback = {
                id = ctx.migration_id,
            },
        }
    if not migration_rollback_ok then
        toast {
            message = tostring(migration_rollback_response),
            kind = "error",
        }
    end
    M.fetch_service_detail(ctx.selected_service)
end

function M.migration_discard(): ()
    local confirmed = confirm {
        title = i18n.tr("Descartar o banco antigo?"),
        message = i18n.tr(
            "O serviço do banco antigo é removido, com os dados dele. Sem "
                .. "volta."
        ),
        confirm_label = i18n.tr("Descartar"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    local migration_discard_ok, migration_discard_response =
        State.api:rpc_checked {
            MigrationDiscard = {
                id = ctx.migration_id,
            },
        }
    if not migration_discard_ok then
        toast {
            message = tostring(migration_discard_response),
            kind = "error",
        }
        return
    end
    ctx.view = "projects"
    ctx.selected_service = ""
    toast { message = i18n.tr("Banco antigo descartado"), kind = "success" }
end

return M
