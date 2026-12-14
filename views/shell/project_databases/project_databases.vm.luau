--!strict
-- project_databases.vm.luau — aba "Bancos compartilhados" do projeto: o
-- formulário de "usar um banco compartilhado", a edição de um database e a URL
-- mostrada. As listas (databases e servidores) são do snapshot e chegam por
-- prop; quem recarrega a lista é handlers/projects/project_databases.luau. O
-- database é do PROJETO (a env var é do projeto), por isso mora aqui e não no
-- serviço.

local Stores = require("../../scripts/infra/screen_stores")
local ManagedDatabase = require("../../scripts/domain/managed_database")

local function api()
    return require("../../scripts/infra/state").api
end

local function reload()
    require("../../scripts/handlers/projects/project_databases").load()
end

-- Uma linha da lista (montada por handlers/projects/project_databases).
type Row = {
    id: string,
    name: string,
    env_var: string,
    url: string,
    limit: string,
    timeout: string,
}

local function rows(vm: ShellProjectDatabasesVm): { Row }
    -- `type = list`: chega tabela, ou "" antes de o store ter o valor.
    local list: unknown = vm.props.databases
    return if type(list) == "table" then list :: { Row } else {}
end

local function row_by_id(vm: ShellProjectDatabasesVm, id: string): Row?
    for _, row in ipairs(rows(vm)) do
        if row.id == id then
            return row
        end
    end
    return nil
end

-- O formulário de criar (`new`) ou de editar (`edit`).
local function form(
    vm: ShellProjectDatabasesVm,
    which: "new" | "edit"
): ManagedDatabase.Form
    if which == "edit" then
        return {
            env = vm.edit_env,
            limit = vm.edit_limit,
            timeout = vm.edit_timeout,
            overwrite = vm.edit_overwrite,
            skip_env = vm.edit_skip_env,
        }
    end
    return {
        env = vm.env,
        limit = vm.limit,
        timeout = vm.timeout,
        overwrite = vm.overwrite,
        skip_env = vm.skip_env,
    }
end

return {
    store = Stores.project_databases,
    state = {
        -- usar um banco compartilhado
        server = "",
        name = "",
        env = "",
        limit = "",
        timeout = "",
        overwrite = false,
        skip_env = false,
        -- editar um database existente
        edit_id = "",
        edit_name = "",
        edit_env = "",
        edit_limit = "",
        edit_timeout = "",
        edit_overwrite = false,
        edit_skip_env = false,
        -- a URL de conexão mostrada
        url = "",
        url_short = "",
    },
    reset_on = { "project_id" },

    commands = {
        show = function(vm: ShellProjectDatabasesVm, id: string)
            local row = row_by_id(vm, id)
            if row then
                vm.url = row.url
                vm.url_short = row.name .. " → " .. row.env_var
            end
        end,

        copy_url = function(vm: ShellProjectDatabasesVm)
            copy(vm.url)
            toast {
                message = i18n.tr("Copiado para a área de transferência"),
                kind = "success",
            }
        end,

        edit = function(vm: ShellProjectDatabasesVm, id: string)
            local row = row_by_id(vm, id)
            if not row then
                return
            end
            vm:reset("edit_overwrite", "edit_skip_env")
            vm.edit_id = row.id
            vm.edit_name = row.name
            vm.edit_env = row.env_var or ""
            vm.edit_limit = row.limit or ""
            vm.edit_timeout = row.timeout or ""
        end,

        cancel_edit = function(vm: ShellProjectDatabasesVm)
            vm:reset(
                "edit_id",
                "edit_name",
                "edit_env",
                "edit_limit",
                "edit_timeout",
                "edit_overwrite",
                "edit_skip_env"
            )
        end,

        save_edit = function(vm: ShellProjectDatabasesVm)
            local client = api()
            if not client or vm.edit_id == "" then
                return
            end
            local problem =
                ManagedDatabase.update(client, vm.edit_id, form(vm, "edit"))
            if problem ~= nil then
                toast { message = problem, kind = "error" }
                return
            end
            toast {
                message = i18n.tr("Database atualizado"),
                kind = "success",
            }
            vm:reset(
                "edit_id",
                "edit_name",
                "edit_env",
                "edit_limit",
                "edit_timeout",
                "edit_overwrite",
                "edit_skip_env"
            )
            reload()
        end,

        use = function(vm: ShellProjectDatabasesVm)
            local client = api()
            if
                not client
                or vm.name:gsub("%s", "") == ""
                or vm.server == ""
            then
                toast {
                    message = i18n.tr(
                        "Escolha o servidor e o nome do database"
                    ),
                    kind = "warning",
                }
                return
            end
            local problem = ManagedDatabase.create(
                client,
                vm.server,
                vm.props.project_id,
                vm.name,
                form(vm, "new")
            )
            if problem ~= nil then
                toast { message = problem, kind = "error" }
                return
            end
            toast { message = i18n.tr("Database criado"), kind = "success" }
            vm:reset(
                "server",
                "name",
                "env",
                "limit",
                "timeout",
                "overwrite",
                "skip_env"
            )
            reload()
        end,

        delete = function(vm: ShellProjectDatabasesVm, id: string)
            local client = api()
            if not client then
                return
            end
            if
                not confirm {
                    title = i18n.tr("Remover database?"),
                    message = i18n.tr(
                        "O database e o usuário são apagados do servidor, com "
                            .. "todos os "
                            .. "dados. Ação irreversível."
                    ),
                    confirm_label = i18n.tr("Remover"),
                    destructive = true,
                }
            then
                return
            end
            local problem = ManagedDatabase.delete(client, id)
            if problem ~= nil then
                toast { message = problem, kind = "error" }
                return
            end
            vm.url = ""
            vm:reset(
                "edit_id",
                "edit_name",
                "edit_env",
                "edit_limit",
                "edit_timeout",
                "edit_overwrite",
                "edit_skip_env"
            )
            reload()
        end,
    },
}
