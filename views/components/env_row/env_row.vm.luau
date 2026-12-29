--!strict
-- env_row.vm.luau — uma variável de ambiente editável no lugar (projeto,
-- serviço ou job). O rascunho é o estado da linha: nada grava sozinho, o OK
-- confirma e grava, o ✕ volta ao gravado. A linha só volta ao gravado sozinha
-- quando o que está gravado muda (prop `row`), então o snapshot que chega a
-- cada segundo não apaga o que se digita. As contas puras vêm de
-- handlers/projects/env_rows.luau; quem grava é o módulo do escopo.

local Kinds = require("../../scripts/types/kinds")
local Protocol = require("../../scripts/types/protocol")
local Stores = require("../../scripts/infra/screen_stores")
local EnvRows = require("../../scripts/handlers/projects/env_rows")

local H = {}

local function decode(value: unknown): EnvRows.Row
    local decoded: unknown = value
    if type(value) == "string" then
        decoded = if value == "" then nil else json.decode(value)
    end
    if type(decoded) == "table" then
        return decoded :: EnvRows.Row
    end
    return {}
end

local function form(vm: ComponentsEnvRowVm): EnvRows.Draft
    return {
        key = vm.key,
        value = vm.value,
        use_secret = vm.use_secret,
        secret = vm.secret,
    }
end

-- O que mudou em relação ao gravado: a chave nova (ou nil) e o valor novo.
local function changes(
    vm: ComponentsEnvRowVm
): (string?, Protocol.EnvVarValue?)
    return H.changes(decode(vm.props.row), form(vm))
end

-- Quem grava: o job tem o seu (job_env_core), projeto e serviço dividem um.
local function write(
    scope: Kinds.EnvScope,
    key: string,
    rename_to: string?,
    new_value: Protocol.EnvVarValue?
): boolean
    if scope == "job" then
        return require("../../scripts/handlers/jobs/job_env_core").row_apply(
            key,
            rename_to,
            new_value
        )
    end
    return H.row_apply(scope, key, rename_to, new_value)
end

local function load(vm: ComponentsEnvRowVm)
    local saved = EnvRows.saved_state(decode(vm.props.row))
    vm.key = saved.key
    vm.value = saved.value
    vm.use_secret = saved.use_secret
    vm.secret = saved.secret
end

local State = require("../../scripts/infra/state")
local Stream = require("../../scripts/handlers/shell/stream")
local Services = require("../../scripts/handlers/services/services")

-- Devolve se gravou tudo (numa recusa o toast já foi mostrado).
function H.row_apply(
    scope: Kinds.EnvScope,
    key: string,
    rename_to: string?,
    new_value: Protocol.EnvVarValue?
): boolean
    local api = State.api
    local is_service = scope == "service"
    local project_id = is_service and (Stores.service.service_project_id or "")
        or (Stores.selection_project.selected_project_id or "")
    local service_id = is_service
            and (Stores.selection_service.selected_service or "")
        or nil
    if not api or project_id == "" or (is_service and service_id == "") then
        return false
    end
    if new_value ~= nil then
        local value_ok, value_response = api:rpc_checked {
            EnvValueSet = {
                project_id = project_id,
                service_id = service_id,
                key = key,
                value = new_value,
            },
        }
        if not value_ok then
            toast { message = tostring(value_response), kind = "error" }
            return false
        end
    end
    if rename_to ~= nil then
        local rename_ok, rename_response = api:rpc_checked {
            EnvKeyRename = {
                project_id = project_id,
                service_id = service_id,
                from = key,
                to = rename_to,
            },
        }
        if not rename_ok then
            -- O valor (se mudou) já foi gravado; a chave nova fica por gravar.
            toast { message = tostring(rename_response), kind = "error" }
            if is_service and service_id then
                Services.fetch_service_detail(service_id)
            end
            Stream.refresh_now()
            return false
        end
    end
    toast {
        message = i18n.tr("Variável salva: ") .. (rename_to or key),
        kind = "success",
    }
    if is_service and service_id then
        Services.fetch_service_detail(service_id)
    end
    Stream.refresh_now()
    return true
end

local Mod = require("../../scripts/handlers/projects/env_rows")
local Helpers = require("../../scripts/support/helpers")

-- O que mudou em relação ao gravado: a chave nova (ou nil) e o EnvVarValue
-- novo (ou nil).
function H.changes(
    row: EnvRows.Row,
    state: EnvRows.Draft
): (string?, Protocol.EnvVarValue?)
    local key = Helpers.trim(state.key)
    local rename_to: string? = nil
    if key ~= row.key then
        rename_to = key
    end
    local new_value: Protocol.EnvVarValue? = nil
    if state.use_secret then
        if not Mod.is_secret_row(row) or state.secret ~= row.secret_name then
            new_value = { Secret = state.secret }
        end
    elseif
        Mod.is_secret_row(row) or state.value ~= tostring(row.value or "")
    then
        new_value = { Plain = state.value }
    end
    return rename_to, new_value
end

-- Antes do OK gravar: recusa chave inválida e "usar secret" sem secret
-- escolhido, e pede confirmação listando o que muda. `footer` fecha a mensagem
-- ("Vale no próximo deploy.").
function H.confirm_save(
    key: string,
    row: EnvRows.Row,
    rename_to: string?,
    new_value: Protocol.EnvVarValue?,
    footer: string
): boolean
    if rename_to ~= nil and not Helpers.valid_env_key(rename_to) then
        toast {
            message = i18n.tr('Nome inválido: "')
                .. rename_to
                .. i18n.tr(
                    '" — use letras, dígitos e _, sem começar por dígito'
                ),
            kind = "error",
        }
        return false
    end
    if
        new_value ~= nil
        and new_value.Secret ~= nil
        and new_value.Secret == ""
    then
        toast { message = i18n.tr("escolha um secret"), kind = "warning" }
        return false
    end
    local lines = {}
    if new_value ~= nil and new_value.Secret ~= nil then
        table.insert(
            lines,
            i18n.tr('passa a usar o secret "') .. new_value.Secret .. '"'
        )
    elseif new_value ~= nil and row.kind == "secret" then
        table.insert(
            lines,
            i18n.tr('deixa de usar o secret "')
                .. tostring(row.secret_name)
                .. i18n.tr('" e passa a ter o valor digitado')
        )
    elseif new_value ~= nil then
        table.insert(lines, i18n.tr("o valor muda para o que foi digitado"))
    end
    if rename_to ~= nil then
        table.insert(
            lines,
            i18n.tr('a chave muda de "')
                .. key
                .. i18n.tr('" para "')
                .. rename_to
                .. '"'
        )
    end
    return confirm {
        title = i18n.tr("Salvar a variável?"),
        message = '"'
            .. key
            .. '":\n\n• '
            .. table.concat(lines, "\n• ")
            .. "\n\n"
            .. footer,
        confirm_label = i18n.tr("Salvar"),
    }
end

return {
    store = Stores.env_secret_options,
    state = {
        key = "",
        value = "",
        use_secret = false,
        secret = "",
    },
    reset_on = { "row" },

    init = function(vm: ComponentsEnvRowVm)
        load(vm)
    end,

    computed = {
        dirty = function(vm: ComponentsEnvRowVm)
            local rename_to, new_value = changes(vm)
            return rename_to ~= nil or new_value ~= nil
        end,
    },

    commands = {
        undo = function(vm: ComponentsEnvRowVm)
            load(vm)
        end,

        save = function(vm: ComponentsEnvRowVm)
            local row = decode(vm.props.row)
            local key = row.key
            local rename_to, new_value = changes(vm)
            if key == nil or (rename_to == nil and new_value == nil) then
                return
            end
            local footer = if vm.props.scope == "job"
                then i18n.tr("Vale na próxima execução.")
                else i18n.tr("Vale no próximo deploy.")
            if not H.confirm_save(key, row, rename_to, new_value, footer) then
                return
            end
            -- Numa recusa o rascunho fica: o que foi digitado não se perde.
            if write(vm.props.scope, key, rename_to, new_value) then
                load(vm)
            end
        end,
    },
}
