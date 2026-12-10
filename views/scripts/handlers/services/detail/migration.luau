--!strict
--!nolint FunctionUnused
-- handlers/services/detail/migration.luau — migração para banco compartilhado (aba Migrar).
-- Parte de handlers/services/services.luau (a fachada); as funções ficam em `M`
-- (detail/hub.luau), a tabela única que os consumidores e os testes enxergam.

local Screens = require("../../../infra/screen_stores")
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
    Screens.service.service_can_migrate = can_migrate and true or false
    Screens.migrar.migration_has = false
    Screens.migrar.migration_can_finish = false
    if not can_migrate or not api then
        if ctx.tab == "migrar" then
            ctx.tab = "general"
        end
        return
    end
    for _, key in ipairs({
        "store.migrar.migration_status",
        "migration_message",
    }) do
        if ctx[key] == nil then
            ctx[key] = ""
        end
    end
    Screens.service.migration_default_database = default_source_database(spec, project_env)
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
    Screens.migrar.migration_destinations = json.array(dests)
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
                Screens.migrar.migration_steps = json.array(steps)
                Screens.migrar.migration_status = migration.status
                State.session.migration_id = migration.id
                Screens.migrar.migration_has = true
                Screens.migrar.migration_can_finish = migration.status == "Completed"
                        and true
                    or false
                return
            end
        end
    end
end

return M
